# The writer of the e2e stack: an unprivileged user in front of root owned
# directories. A fresh named volume mounted at one of these paths receives its
# content and its owner from the image, so the volumes start root owned, with a
# nested tree inside, and no container needs root at runtime.
FROM mwaeckerlin/very-base
USER root
RUN mkdir -p /app/granted /app/untouched /app/nested/deep/deeper
RUN touch /app/nested/deep/file
USER somebody
