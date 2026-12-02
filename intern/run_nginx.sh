#!/bin/sh
# Mục 4.1.2 – chạy trang tĩnh bằng image nginx có sẵn. Viết lệnh bên dưới.
# Script phải chạy được nhiều lần liên tiếp mà không lỗi.
#!/bin/sh
# Mục 4.1.2 – chạy trang tĩnh bằng image nginx có sẵn. Viết lệnh bên dưới.
# Script phải chạy được nhiều lần liên tiếp mà không lỗi.
#!/bin/sh
set -eu
docker rm -f trang-gioi-thieu, >/dev/null 2>&1 || true
docker run -d \
  --name trang-gioi-thieu \
  --restart unless-stopped \
  -p 8082:80 \
  -v "$(pwd)/intern/site:/usr/share/nginx/html:ro" \
  nginx:1.27-alpine