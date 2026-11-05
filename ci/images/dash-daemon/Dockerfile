FROM dashpay/dashd:23.1.10@sha256:37071aec15848ef7b5d53e3531197a9e2fad45752ff23ce8f3f447c07b3590c5
USER root
RUN apt-get update -y && apt-get upgrade -y
RUN apt-get install -y jq curl iputils-ping net-tools vim socat
USER dash:1000
COPY ./scripts /scripts
EXPOSE 9998 9999 19998 19999 19898 19899 28332
ENTRYPOINT ["/scripts/entrypoint.sh"]
CMD ["dashd"]
