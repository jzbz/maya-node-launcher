FROM dashpay/dashd:24.0.6@sha256:89d7f16dc4f8b17ddf6b25b695d28adc15d51a8c95f30c670f1e0ffefd412e65
USER root
RUN apt-get update -y && apt-get upgrade -y
RUN apt-get install -y jq curl iputils-ping net-tools vim socat
USER dash:1000
COPY ./scripts /scripts
EXPOSE 9998 9999 19998 19999 19898 19899 28332
ENTRYPOINT ["/scripts/entrypoint.sh"]
CMD ["dashd"]
