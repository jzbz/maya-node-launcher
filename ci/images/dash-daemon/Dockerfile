FROM dashpay/dashd:24.0.3@sha256:b78b29b3e21c60b636931207a58df9655fd5644233e3c5891b090bad561bc1c7
USER root
RUN apt-get update -y && apt-get upgrade -y
RUN apt-get install -y jq curl iputils-ping net-tools vim socat
USER dash:1000
COPY ./scripts /scripts
EXPOSE 9998 9999 19998 19999 19898 19899 28332
ENTRYPOINT ["/scripts/entrypoint.sh"]
CMD ["dashd"]
