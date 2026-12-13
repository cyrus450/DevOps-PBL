FROM busybox:1.37.0
ARG VERSION
WORKDIR /www
COPY index.html .
RUN case "$VERSION" in v1|v2) ;; *) exit 1 ;; esac && \
    sed -i "s/@VERSION@/$VERSION/g" index.html && \
    echo "$VERSION" > version && echo ready > readyz
USER 65532:65532
EXPOSE 8080
CMD ["httpd","-f","-p","8080","-h","/www"]
