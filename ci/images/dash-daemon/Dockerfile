FROM dashpay/dashd:23.1.8@sha256:d5e60aa67fae5237e35ec40551d8101899da1488e82d73fe735cbf12a32ce935
USER root
RUN apt-get update -y && apt-get upgrade -y
RUN apt-get install -y jq curl iputils-ping net-tools vim socat
USER dash:1000
COPY ./scripts /scripts
EXPOSE 9998 9999 19998 19999 19898 19899 28332
ENTRYPOINT ["/scripts/entrypoint.sh"]
CMD ["dashd"]
