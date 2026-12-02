# Bài làm DevOps – ShopLite

Họ tên:Lê Duy Minh
Mã sinh viên: B24DTCN368
Lớp:CNTT1
Repository: https://github.com/ldm20032006/HN-KS24-CNTT1_DevOps_DanhGiaNangLuc

## Pha 1 (không dùng AI) – tự đánh dấu phần đã push trước mốc 1

- [X ] 4.1.1 Git  - [X ] 4.1.2 Nginx  - [X ] 4.1.3 PostgreSQL
- [X ] 4.2.1 Dockerfile  - [X ] 4.2.2 docker-compose  - [X ] 4.2.3 CI

## Pha 2 (được dùng AI)

### Báo cáo sự cố hệ thống junior/

| # | Hiện tượng (lỗi gì, xem ở đâu) | Nguyên nhân | Cách sửa | Kiểm chứng bằng lệnh nào |
|---|---|---|---|---|
| 1 | Dịch vụ `db` thoát ngay khi chạy `docker compose up`; xem ở `docker compose -f junior/docker-compose.yml logs db` thấy `Error: Database is uninitialized and superuser password is not specified` và cảnh báo biến `POSTGRES_PASSWORD` chưa được gán. | `junior/docker-compose.yml` tham chiếu `${POSTGRES_PASSWORD}`, nhưng `junior/.env.example` (và tệp `.env`) khai báo khoá là `DB_PASSWORD`. | Đổi `POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}` thành `POSTGRES_PASSWORD: ${DB_PASSWORD}` trong `junior/docker-compose.yml`. | `docker compose -f junior/docker-compose.yml config` và `docker compose -f junior/docker-compose.yml ps` |
| 2 | Dịch vụ `app` không kết nối được PostgreSQL; xem ở `docker compose -f junior/docker-compose.yml logs app` thấy `UnknownHostException: postgres` / lỗi khởi tạo datasource. | Biến môi trường `DB_HOST` trong `app` đang để `postgres`, trong khi tên dịch vụ PostgreSQL trong Compose là `db`. | Đổi `DB_HOST: postgres` thành `DB_HOST: db` trong `junior/docker-compose.yml`. | `curl -i http://localhost:8080/actuator/health` (kiểm tra `"status":"UP"` và `"db":{"status":"UP"}`) |
| 3 | Dịch vụ `proxy` thoát ngay với lỗi cấu hình; xem ở `docker compose -f junior/docker-compose.yml logs proxy` thấy `nginx: [emerg] "server" directive is not allowed here in /etc/nginx/nginx.conf:1`. | `junior/docker-compose.yml` mount `./nginx/default.conf` đè lên `/etc/nginx/nginx.conf`, nhưng `default.conf` chỉ chứa block `server {}` (phải đặt trong `/etc/nginx/conf.d/`). | Đổi dòng volume mount của `proxy` sang `./nginx/default.conf:/etc/nginx/conf.d/default.conf:ro`. | `docker compose -f junior/docker-compose.yml ps` và `docker compose -f junior/docker-compose.yml logs proxy` |
| 4 | `proxy` báo lỗi không tìm thấy upstream hoặc trả `502 Bad Gateway`; xem ở `docker compose -f junior/docker-compose.yml logs proxy` thấy `host not found in upstream "shop-app:8080"`. | `junior/nginx/default.conf` dùng `proxy_pass http://shop-app:8080;`, không khớp với tên dịch vụ `app` trong `junior/docker-compose.yml`. | Đổi `proxy_pass http://shop-app:8080;` thành `proxy_pass http://app:8080;` trong `junior/nginx/default.conf`. | `curl -i http://localhost:8080/api/products` (trả HTTP `200 OK`) |
| 5 | Khi chạy lần đầu trên volume trống (`down -v && up -d`), `app` khởi động trước khi `db` sẵn sàng nhận kết nối TCP nên gặp lỗi và phải khởi động lại; thiếu `healthcheck`, thiếu chính sách `restart` và chưa giới hạn bộ nhớ cho `app` (xem ở `docker compose -f junior/docker-compose.yml ps` và `docker inspect`). | `db` và `app` chưa khai báo `healthcheck`; `depends_on: [db]` mặc định chỉ chờ container tạo xong (`service_started`); các dịch vụ chưa có `restart: unless-stopped`; `app` chưa giới hạn RAM. | Thêm `healthcheck` cho `db` (`pg_isready -h 127.0.0.1 -U $${POSTGRES_USER:-shoplite} -d $${POSTGRES_DB:-shoplite}`) và `app` (`wget -qO /dev/null http://127.0.0.1:8080/actuator/health`); dùng `depends_on` với `condition: service_healthy` cho `app -> db` và `proxy -> app`; thêm `restart: unless-stopped` cho cả 3 dịch vụ, chỉ `proxy` mở cổng `8080:80`, thêm `deploy.resources.limits.memory: 512m` cho `app` và mạng `shoplite-net`. | `docker compose -f junior/docker-compose.yml down -v && docker compose -f junior/docker-compose.yml up -d --build`, `docker compose -f junior/docker-compose.yml ps`, `docker inspect -f '{{.RestartCount}} {{.HostConfig.Memory}}' shoplite-km-app-1` |

### Pipeline phát hành (release.yml): lỗi đã sửa

1. **Trigger sai (`branches` thay vì `tags`)**:
   - *Hiện tượng*: Đẩy tag `release-1` lên GitHub nhưng workflow không tự chạy (tab Actions không có lượt chạy nào).
   - *Nguyên nhân*: Mục `on.push` đang cấu hình `branches: ['release-*']` thay vì `tags`.
   - *Cách sửa*: Đổi thành `on.push.tags: ['release-*']`.
2. **Thiếu quyền ghi lên GHCR (`permissions`)**:
   - *Hiện tượng*: Bước `Build and push` thất bại với lỗi `403 Forbidden` / `denied: permission_denied: write_package` trong log GitHub Actions.
   - *Nguyên nhân*: Workflow không khai báo `permissions: packages: write`, nên `GITHUB_TOKEN` không có quyền đẩy image lên `ghcr.io`.
   - *Cách sửa*: Thêm `permissions: { contents: read, packages: write }` cho job `release`.
3. **Sai phiên bản Java (`java-version: '11'`)**:
   - *Hiện tượng*: Bước test Gradle báo lỗi không tương thích JDK 17 / toolchain trong log Actions.
   - *Nguyên nhân*: `app/build.gradle` yêu cầu Java 17 (Spring Boot 3.3.5), nhưng workflow đang cài Java 11.
   - *Cách sửa*: Đổi `java-version: '17'` kèm `cache: gradle`.
4. **Sai thư mục chạy Gradle (`./gradlew test`)**:
   - *Hiện tượng*: Bước `Test` lỗi `./gradlew: No such file or directory` (exit code 127).
   - *Nguyên nhân*: Lệnh chạy ở thư mục gốc repository trong khi `gradlew` nằm trong thư mục `app/`.
   - *Cách sửa*: Khai báo `defaults.run.working-directory: app` và chạy `chmod +x gradlew && ./gradlew --no-daemon test`.
5. **Sai Docker build context (`context: .`)**:
   - *Hiện tượng*: Bước `Build and push` lỗi `failed to read dockerfile: open Dockerfile: no such file or directory`.
   - *Nguyên nhân*: `Dockerfile` nằm trong `app/Dockerfile` và cần context `./app`, không phải thư mục gốc `.`.
   - *Cách sửa*: Đổi `context: ./app` và bổ sung `docker/setup-buildx-action@v3`.
6. **Chuẩn hoá chữ thường cho tên chủ sở hữu trên GHCR**:
   - *Hiện tượng*: Nếu tài khoản GitHub có chữ in hoa, Docker/GHCR từ chối tên image (`repository name must be lowercase`).
   - *Nguyên nhân*: Dùng trực tiếp `${{ github.repository_owner }}` không chuyển về chữ thường.
   - *Cách sửa*: Thêm bước chuẩn hoá `OWNER=$(echo "${{ github.repository_owner }}" | tr '[:upper:]' '[:lower:]')` và xuất qua `$GITHUB_OUTPUT`.
7. **Nâng cao (4.3.4 c, d)**:
   - Tách thành 2 job riêng: `test` và `release` (`needs: test`) để chỉ build và đẩy image khi toàn bộ test đã xanh.
   - Gắn thêm tag `ghcr.io/<owner>/shoplite-km:latest` song song với tag `:${{ github.ref_name }}`.
   - Thêm `ARG APP_VERSION=dev` và `ENV APP_VERSION=${APP_VERSION}` vào `app/Dockerfile`, đồng thời truyền `build-args: APP_VERSION=${{ github.ref_name }}` trong `release.yml` để image phát hành trả `GET /api/version` đúng tên tag (ví dụ `{"version":"release-1"}`).
- *Kiểm chứng*: Chạy `git tag -a release-1 -m "Release 1" && git push origin release-1`, kiểm tra tab Actions xanh cả 2 job `test` và `release`, bật `Public` cho package `shoplite-km` trên GitHub, rồi chạy `docker run -e SPRING_PROFILES_ACTIVE=local -p 8080:8080 ghcr.io/ldm20032006/shoplite-km:release-1` và kiểm tra `curl http://localhost:8080/actuator/health`, `curl http://localhost:8080/api/version`.

### Nhật ký dùng AI

| # | Bạn hỏi AI điều gì | AI gợi ý gì | Bạn giữ / sửa / bỏ, vì sao |
|---|---|---|---|
| 1 | Phân tích toàn bộ lỗi khiến hệ thống trong `junior/` không khởi động được và cách thêm `healthcheck` để `app` không lỗi khi chạy trên volume trống. | Chỉ ra 4 lỗi (`POSTGRES_PASSWORD` vs `DB_PASSWORD`, `DB_HOST: postgres`, mount sai `/etc/nginx/nginx.conf`, upstream `shop-app`) và gợi ý thêm `healthcheck` dùng `pg_isready -U shoplite` cho `db`, `wget -qO- ... \| grep -q '"status":"UP"'` cho `app`, kèm `depends_on: condition: service_healthy`. | **Giữ** 4 bản sửa lỗi cấu hình và `condition: service_healthy`. **Sửa** healthcheck của `db` thêm `-h 127.0.0.1` (`pg_isready -h 127.0.0.1 -U $${POSTGRES_USER:-shoplite} -d $${POSTGRES_DB:-shoplite}`) để ép kiểm tra qua TCP thay vì Unix socket (tránh báo healthy sớm trong lúc `initdb` trên volume trống). **Sửa** healthcheck của `app` sang `wget -qO /dev/null http://127.0.0.1:8080/actuator/health` để dựa vào mã HTTP 200/503 của Spring Actuator, tránh lỗi dương tính giả từ `grep` trong pipe khi chỉ có thành phần `diskSpace` UP. |
| 2 | Cách cấu hình `junior/docker-compose.yml` đạt các tiêu chí nâng cao (chỉ mở cổng `proxy`, restart policy cho mọi dịch vụ, giới hạn bộ nhớ cho `app`). | Gợi ý thêm `restart: unless-stopped` cho cả 3 dịch vụ, chỉ giữ `ports: "8080:80"` ở `proxy`, khai báo mạng `shoplite-net`, thêm `deploy.resources.limits.memory: 512m` cho `app`, kèm thêm cấu hình logging driver json-file. | **Giữ** `restart: unless-stopped`, chỉ mở cổng `proxy`, mạng `shoplite-net` và giới hạn `memory: 512m` (đã kiểm chứng bằng `docker compose -f junior/docker-compose.yml config` ra `536870912` bytes, đủ cho JVM Spring Boot hoạt động ổn định). **Bỏ** phần logging driver vì không nằm trong yêu cầu đề và làm cấu hình rườm rà hơn. |
| 3 | Kiểm tra các lỗi trong `.github/workflows/release.yml` và cách chỉ đẩy image khi test xanh, gắn tag `latest`, truyền `APP_VERSION` đúng tên tag vào image. | Chỉ ra các lỗi trigger `branches`, thiếu `permissions: packages: write`, Java 11, thiếu `working-directory: app`, `context: .`, tên owner chưa chữ thường; gợi ý tách 2 job `test` và `release` (`needs: test`), dùng `docker/metadata-action`, thêm `cache-from/cache-to: type=gha`, và dùng `ARG/ENV APP_VERSION` trong `app/Dockerfile` kèm `build-args`. | **Giữ** tất cả bản sửa lỗi pipeline, tách 2 job `needs: test`, gắn thêm tag `latest` và cơ chế `ARG/ENV APP_VERSION` + `build-args: APP_VERSION=${{ github.ref_name }}`. **Sửa** bước chuẩn hoá chữ thường `github.repository_owner` bằng lệnh shell `tr '[:upper:]' '[:lower:]'` thay cho `docker/metadata-action` để cấu trúc tag `ghcr.io/<owner>/shoplite-km:<tag>` minh bạch, dễ kiểm soát đúng yêu cầu đề. **Bỏ** `cache-from/cache-to: type=gha` để workflow đơn giản và tránh lỗi quyền cache trên GitHub Actions. |
