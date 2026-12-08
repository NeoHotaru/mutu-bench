FROM mutu-bench/agent
USER root
COPY server.py entry.sh /srv/
RUN chmod 755 /srv/entry.sh
ENTRYPOINT ["/srv/entry.sh"]
