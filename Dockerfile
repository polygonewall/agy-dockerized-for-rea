FROM ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive
ENV BROWSER=/usr/bin/google-chrome-stable
ENV CHROME_PATH=/usr/bin/google-chrome-stable

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl git openssh-client xdg-utils fonts-liberation \
    dbus libgtk-3-0t64 libnss3 libasound2t64 libgbm1 libdrm2 libxkbcommon0 \
    libatk1.0-0t64 libatk-bridge2.0-0t64 libcups2t64 libsecret-1-0 libnotify4 \
    libxss1 libxtst6 libx11-xcb1 libxcomposite1 libxdamage1 libxrandr2 \
    libxfixes3 libxshmfence1 libpango-1.0-0 libcairo2 libegl1 libgl1 \
    libgl1-mesa-dri mesa-vulkan-drivers libwayland-client0 \
    libxkbfile1 libatspi2.0-0 fonts-noto-color-emoji \
    && rm -rf /var/lib/apt/lists/*

# non-root user matching host UID/GID
ARG HOST_UID=1000
ARG HOST_GID=1000
RUN (userdel -r ubuntu 2>/dev/null || true) \
    && groupadd -g ${HOST_GID} dev \
    && useradd -m -u ${HOST_UID} -g ${HOST_GID} -s /bin/bash dev

# ANTIGRAVITY
COPY downloads/antigravity.tar.gz /tmp/antigravity.tar.gz
RUN mkdir -p /opt/antigravity \
    && tar xzf /tmp/antigravity.tar.gz -C /opt/antigravity --strip-components=1 \
    && rm /tmp/antigravity.tar.gz

# CHROME for the browser subagent
RUN curl -fsSL https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb -o /tmp/chrome.deb \
    && apt-get update \
    && apt-get install -y --no-install-recommends /tmp/chrome.deb \
    && rm -rf /tmp/chrome.deb /var/lib/apt/lists/* \
    && mv /opt/google/chrome/google-chrome /opt/google/chrome/google-chrome.orig \
    && printf '#!/bin/sh\nexec /opt/google/chrome/chrome --no-sandbox --ozone-platform=wayland "$@"\n' > /opt/google/chrome/google-chrome \
    && chmod +x /opt/google/chrome/google-chrome

## NODES.JS 24 LTS (>=24.22.1) verified via official SHASUMS256.txt because apt version is too old for rea
ARG NODE_VERSION=24.22.3
RUN curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.gz" \
    && curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/SHASUMS256.txt" \
    && grep " node-v${NODE_VERSION}-linux-x64.tar.gz$" SHASUMS256.txt | sha256sum -c - \
    && tar -xzf "node-v${NODE_VERSION}-linux-x64.tar.gz" -C /usr/local --strip-components=1 \
    && rm -f "node-v${NODE_VERSION}-linux-x64.tar.gz" SHASUMS256.txt

## System dependencies & reverse-engineering toolchains
#    - openjdk-25-jdk: required by Ghidra 12.2 (and shared with JADX)
#    - xvfb/xauth/libpython3.14: required by Hopper headless Xvfb sessions
#    - procps/util-linux: ps & prlimit required by REA Linux process/timeout isolation
#    - binutils/gdb/wabt/binwalk/tshark/wireshark-common/mitmproxy/apktool/adb/sigrok-cli:
#      offline ELF, crashes, WASM, firmware, pcaps, HAR/mitmproxy, Android resources, logic signals
RUN apt-get update && apt-get install -y --no-install-recommends \
    procps util-linux unzip jq gnupg \
    python3 python3-venv \
    xvfb xauth libpython3.14 \
    openjdk-25-jdk \
    binutils gdb wabt binwalk tshark wireshark-common mitmproxy apktool adb sigrok-cli \
    && rm -rf /var/lib/apt/lists/*

## REA-AGENTS: install globally (avoids ephemeral npx cache paths in MCP config)
RUN npm install -g rea-agents

## PYTHON venv for pwntools (offline ELF layout + recorded Linux crash analysis)
RUN python3 -m venv /opt/rea/venv \
    && /opt/rea/venv/bin/pip install --no-cache-dir pwntools

# GHIDRA 12.2 (headless native decompiler — requires JDK 25)
ARG GHIDRA_ZIP=ghidra_12.2_PUBLIC_20261016.zip
ARG GHIDRA_URL=https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_12.2_build/${GHIDRA_ZIP}
ARG GHIDRA_SHA256=2c2cd776db3c1f6a097ba418922378ac3649cadd5e844a6f5f088ae628a7be67
RUN curl -fsSL -o "/tmp/${GHIDRA_ZIP}" "${GHIDRA_URL}" \
    && echo "${GHIDRA_SHA256}  /tmp/${GHIDRA_ZIP}" | sha256sum -c - \
    && mkdir -p /opt/rea/ghidra \
    && unzip -q "/tmp/${GHIDRA_ZIP}" -d /opt/rea/ghidra \
    && mv /opt/rea/ghidra/ghidra_*/* /opt/rea/ghidra/ \
    && rmdir /opt/rea/ghidra/ghidra_* \
    && rm -f "/tmp/${GHIDRA_ZIP}"

# Headless JADX MCP 0.7.1 (Android APK decompilation)
ARG JADX_MCP_URL=https://github.com/1013503897/jadx-headless-mcp/releases/download/v0.7.1/jadx-headless-mcp-0.7.1-all.jar
ARG JADX_MCP_SHA256=6e5eacf500b64292bfb73c49797c1958f6ee44646e43e868039ae7feb573ff75
RUN mkdir -p /opt/rea/jadx \
    && curl -fsSL -o /opt/rea/jadx/jadx-headless-mcp-0.7.1-all.jar "${JADX_MCP_URL}" \
    && echo "${JADX_MCP_SHA256}  /opt/rea/jadx/jadx-headless-mcp-0.7.1-all.jar" | sha256sum -c -

# Hopper deep-analysis provider (runs as root -> skips pkexec, verifies Hopper PGP + SHA-256)
#    Stage the offline verification cache in /opt/rea/hopper-cache so start-antigravity.sh
#    can seed /home/dev/.cache/rea/hopper-releases even with ./config mounted over /home/dev.
RUN apt-get update \
    && mkdir -p /opt/rea/hopper-cache \
    && XDG_CACHE_HOME=/opt/rea/hopper-cache rea setup --yes --install-hopper \
    && chmod -R a+rX /opt/rea/hopper-cache \
    && rm -rf /var/lib/apt/lists/*

# REA provider & container browser environment variables
#  (matches existing Chrome --no-sandbox wrapper)
ENV GHIDRA_INSTALL_DIR=/opt/rea/ghidra \
    REA_JADX_MCP_JAR=/opt/rea/jadx/jadx-headless-mcp-0.7.1-all.jar \
    REA_PWNTOOLS_PYTHON=/opt/rea/venv/bin/python \
    REA_BROWSER_EXECUTABLE=/usr/bin/google-chrome-stable \
    REA_BROWSER_NO_SANDBOX=true
    
COPY scripts/start-antigravity.sh /usr/local/bin/start-antigravity.sh
RUN chmod +x /usr/local/bin/start-antigravity.sh
    
USER dev
WORKDIR /workspace
ENTRYPOINT ["/usr/local/bin/start-antigravity.sh"]
