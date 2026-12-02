# Datadog stdout and stderr on Azure Container Apps Express

This sample runs Flask under Gunicorn. Datadog's [`serverless-init`](https://docs.datadoghq.com/serverless/google_cloud_run/containers/in_container/python/) is the main container's entrypoint: it launches Gunicorn and forwards its stdout and stderr directly to Datadog when `DD_LOGS_ENABLED=true`. It is not an Azure Container Apps init container, sidecar, or Azure Monitor forwarding rule. Only the wrapper binary is copied into the Python image.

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

The no-key smoke test in South Central US confirmed `Express`, HTTP 200 from Gunicorn, HTTP 204 from `/ready`, and a test ID from `/log-test`. A local Flask test verified the distinct stdout and stderr markers. Azure's live console-log endpoint returned HTTP 404 in this deployment, and Datadog receipt was not tested without a key.
