FROM nginx:alpine
RUN rm -rf /usr/share/nginx/html/*
COPY nginx.conf /etc/nginx/conf.d/default.conf
# Name each path: everything copied here is public.
COPY index.html /usr/share/nginx/html/
COPY assets/css /usr/share/nginx/html/assets/css
COPY assets/images /usr/share/nginx/html/assets/images
COPY assets/js /usr/share/nginx/html/assets/js
