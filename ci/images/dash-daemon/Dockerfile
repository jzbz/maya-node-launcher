FROM dashpay/dashd:24.0.5@sha256:5483a22a0bc52dfc80308bdbfa5f5a251a5cd1e87d05cd5de26af2463d388d10
USER root
RUN apt-get update -y && apt-get upgrade -y
RUN apt-get install -y jq curl iputils-ping net-tools vim socat
USER dash:1000
COPY ./scripts /scripts
EXPOSE 9998 9999 19998 19999 19898 19899 28332
ENTRYPOINT ["/scripts/entrypoint.sh"]
CMD ["dashd"]
