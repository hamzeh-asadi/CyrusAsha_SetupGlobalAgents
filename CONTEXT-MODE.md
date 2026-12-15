# Optional Context Mode integration

GlobalAgents appends the `context-mode` entry to central `mcpServers` only if absent. Existing entries, formatting and credentials are preserved by the new append helper. The defined command uses a locally installed runtime; the configurator does not run npm, Context Mode setup, or hook-trust changes for this integration. An absent executable means the MCP is registered but unavailable until separately installed.

Upstream repo: https://github.com/mksglu/context-mode (reference-only sync; no upstream hooks or plugin files copied). It uses Elastic License 2.0; this project does not redistribute its source as CAT code. Its local SQLite data is outside Git at the runtime's own documented location.

Optional installation: follow the version-specific [official instructions](https://github.com/mksglu/context-mode/blob/main/docs/install/README.md). On Windows v2 requires Node 24.15+ and Git for Windows. Select only your agent and inspect `context-mode setup --dry-run` / `--print <agent>` first. Install/trust native hooks only with explicit authorization; do not use a shared hook file for incompatible hosts. A host without hooks can follow CAT governance and use the MCP only if supported. Run `context-mode doctor` after an authorized installation and verify real output routing in that host. No claim of hook enforcement for unsupported hosts.
