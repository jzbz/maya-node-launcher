FROM dashpay/dashd:24.0.2@sha256:13f2f6d36356eeed05cb01d304e59fb49d7470fb9bc23ac4a3af09da60b8f04f
USER root
RUN apt-get update -y && apt-get upgrade -y
RUN apt-get install -y jq curl iputils-ping net-tools vim socat
USER dash:1000
COPY ./scripts /scripts
EXPOSE 9998 9999 19998 19999 19898 19899 28332
ENTRYPOINT ["/scripts/entrypoint.sh"]
CMD ["dashd"]
