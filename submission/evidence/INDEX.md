# Mục lục bằng chứng — VuHaiTuan 2A202603689

Dataset: `ds-d81031c48c` · v1 `sha256:417e8368e80dc27a` · v2 `sha256:69fc42133faa3405` · v3 `sha256:d7b879937747823a`

## Log đã có (do lệnh CLI sinh ra, copy nguyên văn stdout)

| File | Checkpoint | Nội dung |
|---|---|---|
| `cp1-api-check.log` | CP1 | Kiểm guard TODO 2/3/5/6 bằng API thật của `google-adk 2.16.1` + `langfuse 4.18.0` |
| `cp2-init.log`, `cp2-status.log` | CP2 | `init` đăng ký v1 + gắn nhãn production |
| `cp2-eval-v1.log` | CP2 | Baseline v1: score 71.67% (cat 95.0 / pri 60.0 / esc 60.0) |
| `cp2-immutability-test.log` | CP2 | Sửa bundle đã đăng ký → CLI từ chối chạy vì digest lệch, sau đó hoàn tác |
| `cp2-cp4-ticket-evidence.log` | CP2, CP4, CP5 | Bảng per-ticket: T002/T001 sai gì ở v1, v1→v2 sửa được gì, v2→v3 đắt lên 16.7x |
| `cp3-gate-inconclusive.log` | CP3 | Gate INCONCLUSIVE (n=10 < min_samples 15), exit code 2 |
| `cp3-gate-scratch-temp.log` | CP3 | Gate FAIL với `scratch/v1-temp.yaml` (temperature 0.9), score_drop 0.0667, exit code 1 |
| `cp4-ci-v2.log` | CP4 | `ci --candidate v2.yaml` → PASS, exit code 0 (đây là lệnh GitHub Actions chạy) |
| `cp4-release-paused.log` | CP4 | `release --judge-timeout 0.3` → PAUSED (`rel-2d319d58cf`) |
| `cp4-release-promoted.log`, `cp4-status.log` | CP4 | `release` → PROMOTED (`rel-a403191b0c`), production = v2 |
| `cp5-make-fault.log` | CP5 | Hotfix sinh theo MSSV: "Nâng model để tăng chất lượng phân loại" |
| `cp5-diff-v2-v3.log` | CP5 | Trường pinned khác nhau: `['model']`, `logix-mini → logix-pro` |
| `cp5-release-blocked.log` | CP5 | BLOCKED (`rel-fb5d4ef336`): p95_latency_ratio 1.7358, cost_ratio 16.6566 |
| `cp5-ci-v3-red.log` | CP5 | `ci --candidate v3-hotfix.yaml` → exit code 1 (= check đỏ, chặn merge) |
| `cp5-release-override.log` | CP5 | OVERRIDE-PROMOTED (`rel-4f600fcaf5`), ticket INC-1842 |
| `cp5-eval-after-override.log` | CP5 | Quan sát production = v3: cost/item $0.001649, p95 2045 ms |
| `cp5-rollback.log`, `cp5-status-final.log` | CP5 | Rollback về v2 trong **0.15 giây** (`rel-1f5078951f`), production = v2 |
| `b2-drift.log` | B2 | PSI = 0.1916 → `watch` |
| `b2-eval-peak.log`, `b2-eval-main.log` | B2 | Cùng bundle v2: score 91.67% (thường) vs 85.00% (cao điểm) |

## Ảnh còn phải chụp (cần tài khoản Langfuse / GitHub của tôi)

Các lần chạy trên được thực hiện khi `.env` chưa có key Langfuse nên report ghi `"traced": false`.
Sau khi điền key, chạy `bash scratch/rerun_with_traces.sh` (số liệu không đổi vì mock LLM deterministic),
rồi chụp:

- [ ] `cp1-trace-example1.png` — trace Example 1, thấy span tool `say_hello`
- [ ] `cp1-trace-named.png` — trace `hello-agent-request`, thấy tag `google-adk` + `cookbook` và metadata `example = named-trace`
- [ ] `cp1-trace-pipeline.png` — trace `research-pipeline`, thấy span riêng của `researcher` và `writer` + token
- [ ] `cp1-trace-score.png` — trace `adk-request`, thấy score `user-feedback = 1`
- [ ] `cp2-langfuse-filter-v1.png` — lọc trace theo `version = v1-417e8368`, mở T002 và T001
- [ ] `cp4-pr-green.png` — PR thêm `release/bundles/v2.yaml`, check `eval-gate` xanh
- [ ] `cp4-trace-v1-vs-v2.png` — cùng ticket T001, so trace v1 với v2
- [ ] `cp5-pr-red.png` — PR thêm `release/bundles/v3-hotfix.yaml`, check `eval-gate` đỏ (KHÔNG merge)
- [ ] `cp5-trace-hotfix-1.png`, `cp5-trace-hotfix-2.png` — T001 và T002 ở `version = cand-d7b87993`, thấy latency/cost tăng

Trước khi commit: che toàn bộ key, token và email trong ảnh.
