#!/usr/bin/env bash
# Chạy lại TOÀN BỘ CP2–CP5 + bonus, có gửi trace lên Langfuse.
#
# Dùng khi nào: lần chạy đầu tiên được thực hiện lúc chưa có key Langfuse trong .env
# (tracer tự tắt, report ghi "traced": false). CHECKPOINTS.md yêu cầu lần chạy dùng làm
# bằng chứng phải CÓ trace, nên sau khi điền key vào .env thì chạy lại script này.
#
# Cách chạy (từ thư mục gốc repo):
#   1. Điền LANGFUSE_PUBLIC_KEY / LANGFUSE_SECRET_KEY / LANGFUSE_BASE_URL vào .env
#   2. bash scratch/rerun_with_traces.sh
#
# Script XÓA registry.json, audit_log.jsonl và submission/reports/ rồi dựng lại từ đầu,
# để audit trail chỉ có đúng 5 dòng cần nộp (paused, promoted, blocked, override-promoted, rolled-back).
# Số liệu sẽ giống hệt lần chạy trước vì mock LLM là deterministic theo MSSV.

set -euo pipefail
cd "$(dirname "$0")/.."

PY=${PY:-.venv/bin/python}
TICKET=INC-1842

echo "### 0. Kiểm tra key Langfuse (chỉ dò placeholder, không in giá trị key)"
if grep -q 'pk-lf-\.\.\.' .env 2>/dev/null; then
  echo "    .env vẫn còn key mẫu 'pk-lf-...' -> tracer sẽ tắt. Điền key thật trước khi chạy." >&2
  exit 1
fi

echo "### 0b. Dọn state cũ (chỉ file do CLI sinh ra)"
rm -f release/registry.json release/audit_log.jsonl
rm -f submission/reports/*.json
rm -f release/bundles/v3-hotfix.yaml

echo "### CP2. init + baseline v1"
$PY src/run.py init
$PY src/run.py eval --label production

echo "### CP3. gate INCONCLUSIVE (n=10 < min_samples=15)"
$PY src/run.py eval --bundle release/bundles/v1.yaml --limit 10 --out submission/reports/eval-v1-limit10.json
$PY src/run.py gate --baseline submission/reports/eval-v1-417e8368.json \
                    --candidate submission/reports/eval-v1-limit10.json \
                    --out submission/reports/gate-cp3-inconclusive.json \
  || echo "   (exit $? — 2 = INCONCLUSIVE, đúng như mong đợi)"

echo "### CP3. gate FAIL (scratch/v1-temp.yaml, chỉ đổi temperature 0.2 -> 0.9)"
$PY src/run.py eval --bundle scratch/v1-temp.yaml --out submission/reports/eval-scratch-v1-temp.json
$PY src/run.py gate --baseline submission/reports/eval-v1-417e8368.json \
                    --candidate submission/reports/eval-scratch-v1-temp.json \
                    --out submission/reports/gate-cp3-scratch-temp.json \
  || echo "   (exit $? — 1 = FAIL, đúng như mong đợi)"

echo "### CP4. ci thử trước rồi release: PAUSED -> PROMOTED"
$PY src/run.py ci --candidate release/bundles/v2.yaml
$PY src/run.py release --candidate release/bundles/v2.yaml --judge-timeout 0.3   # -> PAUSED
$PY src/run.py release --candidate release/bundles/v2.yaml                       # -> PROMOTED

echo "### CP5. hotfix của đồng nghiệp: BLOCKED -> override -> rollback"
$PY src/run.py make-fault
$PY src/run.py diff --a release/bundles/v2.yaml --b release/bundles/v3-hotfix.yaml
$PY src/run.py release --candidate release/bundles/v3-hotfix.yaml || true         # -> BLOCKED
$PY src/run.py release --candidate release/bundles/v3-hotfix.yaml \
   --override emergency-promotion-v1 \
   --reason "Sales ep phat hanh trong toi nay; gate FAIL vi cost 16.7x va p95 1.74x, khong vi chat luong. Chap nhan rui ro chi phi trong toi da, se rollback ngay sau khi do tai production." \
   --ticket "$TICKET"                                                             # -> OVERRIDE-PROMOTED
$PY src/run.py eval --label production --out submission/reports/eval-production-after-override.json
$PY src/run.py rollback --to-version 2 \
   --reason "Production v3 (logix-pro) dot cost/item len 16.7x va p95 len 1.74x so voi v2; khong ben vung o tai that. Dua nhan production ve v2." \
   --ticket "$TICKET"

echo "### Bonus B2. drift + eval trên dữ liệu cao điểm"
$PY src/run.py drift
$PY src/run.py eval --label production --dataset peak --out submission/reports/eval-production-peak.json
$PY src/run.py eval --label production --out submission/reports/eval-production-v2-main.json

echo
echo "### Kết quả cuối"
$PY src/run.py status
echo
echo "Xong. Kiểm tra: production phải là v2, audit phải có đủ paused / promoted / blocked /"
echo "override-promoted / rolled-back, và mọi report phải có \"traced\": true."
