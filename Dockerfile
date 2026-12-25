FROM nginx:1.30.9-alpine

WORKDIR /srv/landing
COPY index.html *.css *.js *.png ./
COPY assets/ ./assets/

# Precompress text once. Keep the originals for clients without gzip.
RUN set -eu; for file in *.html *.css *.js; do gzip -c "$file" > "$file.gz"; done

COPY nginx.conf /etc/nginx/nginx.conf
USER nginx
RUN nginx -t

EXPOSE 8080
ENTRYPOINT ["nginx"]
CMD ["-g", "daemon off;"]
