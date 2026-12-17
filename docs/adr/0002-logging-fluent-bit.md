# 0002. Fluent Bit to Azure Log Analytics

**Decision:** Fluent Bit DaemonSet with the `azure` output; retention 30 days (minimum of the service, enough for a course project).

**Alternatives:** Loki + Alloy (not my variant); `azure_logs_ingestion` output (needs an app registration with a client secret).

**Known limitation:** the `azure` output uses the workspace shared key and the legacy Data Collector API,
which Microsoft no longer supports (ingestion still works). The key is stored in Key Vault. Next step: the Logs Ingestion API.
