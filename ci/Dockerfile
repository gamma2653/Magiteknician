# What the Godot jobs in ci.json run in. Keep the version the same as in .github/workflows/build.yml.
FROM buildpack-deps:bookworm
ENV GODOT_VERSION=4.7.2-stable TEMPLATES_VERSION=4.7.2.stable
RUN apt-get update && apt-get install -y --no-install-recommends unzip zip libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*
RUN cd /tmp \
    && curl --fail --silent --show-error --location --output godot.zip \
      "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip" \
    && unzip -q godot.zip && mv "Godot_v${GODOT_VERSION}_linux.x86_64" /usr/local/bin/godot \
    && chmod +x /usr/local/bin/godot && rm godot.zip
RUN templates="/root/.local/share/godot/export_templates/${TEMPLATES_VERSION}" && mkdir -p "$templates" && cd /tmp \
    && curl --fail --silent --show-error --location --output templates.tpz \
      "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz" \
    && unzip -q -j templates.tpz templates/version.txt templates/windows_release_x86_64.exe \
      templates/windows_release_x86_64_console.exe templates/linux_release.x86_64 templates/macos.zip -d "$templates" \
    && rm templates.tpz
