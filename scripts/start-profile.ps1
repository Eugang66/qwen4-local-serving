[CmdletBinding()]
param(
    [ValidateSet('fast-128k', 'long-256k')]
    [string]$Profile = 'fast-128k',
    [string]$HomeDir = 'C:\dsh_model_home',
    [switch]$PrintOnly
)

# Launch using a machine-readable profile. The profile JSON is the declared config;
# start.ps1 is the verified argument assembler.
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$profilePath = Join-Path $RepoRoot "profiles\$Profile.json"
if (-not (Test-Path -LiteralPath $profilePath)) { throw "Profile not found: $profilePath" }
$p = Get-Content -LiteralPath $profilePath -Raw -Encoding UTF8 | ConvertFrom-Json

$map = @{
    context_size = 'ContextSize'; parallel_slots = 'ParallelSlots'; server_name = 'ServerName'
    port = 'Port'; bind_address = 'BindAddress'; webui = 'WebUI'
    reasoning = 'Reasoning'; reasoning_effort = 'ReasoningEffort'; reasoning_budget = 'ReasoningBudget'
    reasoning_budget_message = 'ReasoningBudgetMessage'; reasoning_format = 'ReasoningFormat'
    preserve_reasoning = 'PreserveReasoning'; temperature = 'Temperature'; top_p = 'TopP'
    top_k = 'TopK'; min_p = 'MinP'; presence_penalty = 'PresencePenalty'; repeat_penalty = 'RepeatPenalty'
    seed = 'Seed'; gpu_layers = 'GpuLayers'; flash_attention = 'FlashAttention'
    cache_type_k = 'CacheTypeK'; cache_type_v = 'CacheTypeV'; threads = 'Threads'
    moe_cache_fit = 'MoeCacheFit'; moe_cache_mib = 'MoeCacheMiB'; moe_cache_cpu_share = 'MoeCacheCpuShare'
    load_mode = 'LoadMode'; lazy_mode = 'LazyMode'; cache_ram_mib = 'CacheRamMiB'
    batch_size = 'BatchSize'; ubatch_size = 'UbatchSize'; fit_target_mib = 'FitTargetMiB'
    mtp_enabled = 'MtpEnabled'; vision_projector = 'VisionProjector'
}
$params = @{ HomeDir = $HomeDir }
foreach ($prop in $p.PSObject.Properties) {
    if ($map.ContainsKey($prop.Name)) { $params[$map[$prop.Name]] = $prop.Value }
}
if ($PrintOnly) {
    [pscustomobject]@{ profile = $Profile; profile_path = $profilePath; parameters = $params } | ConvertTo-Json -Depth 6
    exit 0
}
Write-Host "Using profile '$Profile' from $profilePath"
& (Join-Path $PSScriptRoot 'start.ps1') @params
exit $LASTEXITCODE
