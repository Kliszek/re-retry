# FIX: Force the platform to linux/amd64 (Required for ilasm/ildasm binaries)
FROM --platform=linux/amd64 ubuntu:22.04

# Prevent interactive prompts
ENV DEBIAN_FRONTEND=noninteractive

# Environment variables for Android SDK
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV PATH=$PATH:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$ANDROID_SDK_ROOT/build-tools/34.0.0

# 1. Install System Dependencies
# Added 'openssl' (for Makefile key gen) and 'patch' (for Makefile patches)
RUN apt-get update && apt-get install -y \
    openjdk-17-jdk \
    make \
    curl \
    wget \
    unzip \
    git \
    libxml2-utils \
    bsdmainutils \
    libicu-dev \
    openssl \
    patch \
    && rm -rf /var/lib/apt/lists/*

# 2. Install .NET 8 SDK
RUN wget https://packages.microsoft.com/config/ubuntu/22.04/packages-microsoft-prod.deb -O packages-microsoft-prod.deb \
    && dpkg -i packages-microsoft-prod.deb \
    && rm packages-microsoft-prod.deb \
    && apt-get update \
    && apt-get install -y dotnet-sdk-8.0

# 3. Install ILASM and ILDASM (Manual Installation - Linux x64)
RUN curl -L -o ilasm.zip https://www.nuget.org/api/v2/package/runtime.linux-x64.Microsoft.NETCore.ILAsm/8.0.0 \
    && unzip ilasm.zip -d /tmp/ilasm \
    && mv /tmp/ilasm/runtimes/linux-x64/native/ilasm /usr/local/bin/ilasm \
    && chmod +x /usr/local/bin/ilasm \
    && rm -rf ilasm.zip /tmp/ilasm

RUN curl -L -o ildasm.zip https://www.nuget.org/api/v2/package/runtime.linux-x64.Microsoft.NETCore.ILDasm/8.0.0 \
    && unzip ildasm.zip -d /tmp/ildasm \
    && mv /tmp/ildasm/runtimes/linux-x64/native/ildasm /usr/local/bin/ildasm \
    && chmod +x /usr/local/bin/ildasm \
    && rm -rf ildasm.zip /tmp/ildasm

# 4. Install Apktool
ENV APKTOOL_VERSION=2.9.3
RUN curl -L -o /usr/local/bin/apktool.jar https://github.com/iBotPeaches/Apktool/releases/download/v${APKTOOL_VERSION}/apktool_${APKTOOL_VERSION}.jar \
    && echo '#!/bin/bash\njava -jar /usr/local/bin/apktool.jar "$@"' > /usr/local/bin/apktool \
    && chmod +x /usr/local/bin/apktool

# 5. Install Android SDK Build Tools
RUN mkdir -p ${ANDROID_SDK_ROOT}/cmdline-tools \
    && curl -o sdk.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip \
    && unzip sdk.zip -d ${ANDROID_SDK_ROOT}/cmdline-tools \
    && mv ${ANDROID_SDK_ROOT}/cmdline-tools/cmdline-tools ${ANDROID_SDK_ROOT}/cmdline-tools/latest \
    && rm sdk.zip

RUN yes | sdkmanager --licenses > /dev/null \
    && sdkmanager "build-tools;34.0.0" "platform-tools"

# 6. Setup Workspace
WORKDIR /app
COPY . /app
RUN mkdir -p /output

# 7. Configure Entrypoint
RUN echo '#!/bin/bash\n\
set -e\n\
\n\
if [ ! -f "original.apk" ]; then\n\
    echo "Error: original.apk not found in /app directory."\n\
    exit 1\n\
fi\n\
\n\
echo "--- Starting Build ---"\n\
make\n\
\n\
echo "--- Build Complete. Copying Final APK ---"\n\
# The Makefile outputs to dist/signed.apk\n\
if [ -f "dist/signed.apk" ]; then\n\
    cp -v dist/signed.apk /output/patched.apk\n\
else\n\
    echo "Error: Build finished but dist/signed.apk was not found."\n\
    exit 1\n\
fi\n\
\n\
echo "Done. Check ./output/patched.apk"' > /entrypoint.sh \
&& chmod +x /entrypoint.sh

CMD ["/entrypoint.sh"]
