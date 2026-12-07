FROM ghcr.io/cirruslabs/flutter:3.38.5 AS build

# The release image can lag behind stable; pin the SDK independently of the base.
ARG APP_FLUTTER_VERSION=3.47.9
ENV FLUTTER_VERSION=${APP_FLUTTER_VERSION}
RUN git -C /sdks/flutter fetch --depth 1 origin tag "${APP_FLUTTER_VERSION}" \
    && git -C /sdks/flutter checkout --detach "${APP_FLUTTER_VERSION}" \
    && flutter --version \
    && flutter precache --web

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN dart run tool/build_web.dart

FROM nginx:alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80
