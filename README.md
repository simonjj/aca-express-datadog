# Datadog stdout and stderr on Azure Container Apps Express

This sample runs Flask under Gunicorn. Datadog's [`serverless-init`](https://docs.datadoghq.com/serverless/google_cloud_run/containers/in_container/python/) is the main container's entrypoint: it launches Gunicorn and forwards its stdout and stderr directly to Datadog when `DD_LOGS_ENABLED=true`. It is not an Azure Container Apps init container, sidecar, or Azure Monitor forwarding rule. Only the wrapper binary is copied into the Python image.

## Verified in Datadog Log Explorer

Datadog indexed two records from the same ACA Express request: one from stdout and one from stderr.

![Datadog Log Explorer showing two log records for the same probe ID: stdout and stderr](docs/datadog-log-explorer.png)

## Required Image Modifications

Keep your workload image as the base and copy only `/datadog-init` from the Datadog image. Set the wrapper as the main container's entrypoint in exec (JSON array) form. In an explicit `CMD`, put the full command your image used to run, including any original entrypoint script and default arguments.

```dockerfile
FROM datadog/serverless-init:1 AS datadog
FROM your-workload-image:tag

COPY --from=datadog /datadog-init /usr/local/bin/datadog-init
ENTRYPOINT ["/usr/local/bin/datadog-init"]
CMD ["/usr/local/bin/workload-entrypoint", "my-server", "--port", "8000"]
```

Replace the example `CMD` with your own startup command. If the original `ENTRYPOINT` ran a bootstrap script, keep that script and its arguments so initialization still happens; don't skip straight to the server binary. If the original image used only `CMD`, restate that command in full. Setting a new `ENTRYPOINT` clears an inherited `CMD`, so don't rely on the base image's defaults. See the [sample Dockerfile](src/Dockerfile) for the Gunicorn version.

Set these environment variables on the ACA Express container at runtime:

- `DD_LOGS_ENABLED=true` to enable log forwarding.
- `DD_API_KEY` from a Container Apps secret via `secretRef`. Don't bake the key into the image.
- `DD_SITE` to the site for your Datadog account (for example, `datadoghq.com` for US1).

Use a Linux base and target architecture compatible with the Datadog binary; this pattern isn't suitable for every image. Don't bake device nodes into an Express image. No application code changes are needed if the workload already logs to stdout and stderr. This setup doesn't collect logs written only to files.

## Deploy

You need Azure Developer CLI (`azd` 1.35.0-beta.1 or later) and an Azure subscription with Express access in your target region. The [image workflow](.github/workflows/image.yml) builds a Linux AMD64 image. This sample uses a public image because private registry image imports failed in the Express test deployment. If you rebuild in a fork, make the new package public before deploying. For reproducible deployments, replace `main` below with the image's commit tag or use its digest.

```powershell
azd auth login
azd env new ex-dd-logging --subscription <subscription-id> --location southcentralus
azd env set AZURE_RESOURCE_GROUP ex-dd-logging
azd env set DD_SITE datadoghq.com # US1; change this to match your Datadog account
azd env set WEB_IMAGE ghcr.io/simonjj/aca-express-datadog:main
```

In PowerShell 7, enter your Datadog **API key** into the masked prompt. Don't put the key in an `azd env set` command or a source file. Bicep receives a secure parameter, and the app reads it through `secretRef`.

```powershell
$env:DD_API_KEY = Read-Host 'Datadog API key' -MaskInput
try {
    azd provision
} finally {
    Remove-Item Env:\DD_API_KEY
}
```

`azd provision` applies both the image and the app configuration through Bicep. For a startup-only smoke test, omit `DD_API_KEY`; this explicitly disables Datadog log shipping. Supply the key and rerun `azd provision` to enable it. For subsequent updates, change `WEB_IMAGE` if needed and supply the key again.

## Verify

Confirm the environment reports `Express`, then get the endpoint from `azd`:

```powershell
az containerapp env list -g ex-dd-logging --query '[].{mode:properties.environmentMode,region:location}' -o table
$url = azd env get-value SERVICE_WEB_ENDPOINT_URL
Invoke-RestMethod "$url/"
$test = Invoke-RestMethod -Method Post "$url/log-test"
$test.test_id
```

In Datadog Logs Explorer, search the last 15 minutes for each marker, replacing `<id>` with the returned ID:

```text
service:aca-express-datadog "aca_probe_stdout_<id>"
service:aca-express-datadog "aca_probe_stderr_<id>"
```

Both records must appear in Datadog to verify delivery. An HTTP 200 or the presence of the markers in Azure console logs verifies the workload emitted the records, not that Datadog received them. The public probe generates two synthetic messages; it does not log caller-supplied content. Remove the probe endpoint before adapting the sample for production.

Verified in South Central US: Azure reported `Express`, Gunicorn returned HTTP 200, and `/ready` returned HTTP 204. With Datadog Log Management active and the API key configured, Datadog Logs Explorer showed two separate indexed records for test ID `cbf1b665f2164246b90ba971637b1b40`: one from stdout and one from stderr.
