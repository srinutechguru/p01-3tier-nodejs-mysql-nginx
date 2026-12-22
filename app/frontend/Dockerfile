FROM nginxinc/nginx-unprivileged:1.27-alpine
LABEL maintainer="srinutechguru@gmail.com"
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/index.html
EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s CMD wget -qO- http://localhost:8080/health || exit 1
