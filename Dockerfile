FROM mwaeckerlin/very-base AS build
RUN $PKG_INSTALL g++
COPY allow.cpp .
RUN g++ -static -Os -flto=auto -ffunction-sections -fdata-sections \
        -Wl,--gc-sections -Wl,-s -std=c++20 -o /allow allow.cpp
RUN strip -s -R .comment -R .gnu.version --strip-unneeded /allow
RUN mkdir /app

FROM mwaeckerlin/scratch
ENV CONTAINERNAME="allow-write-access"
COPY --from=build /app /app
COPY --from=build /allow /usr/bin/allow
# changing the owner of files that belong to someone else needs root
USER root
ENTRYPOINT ["/usr/bin/allow"]
