# ============================================================
# Oracle Cloud A1.Flex Instance Creation Retry Script
# For Windows (PowerShell)
# ============================================================
# Fill in the CONFIG section below with your own values,
# then run:
#   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
#   .\retry_oracle.ps1
# ============================================================

# ---- CONFIG (edit these) -----------------------------------

$tenancyId   = "ocid1.tenancy.oc1..YOUR_TENANCY_OCID"
$subnetId    = "ocid1.subnet.oc1.YOUR_SUBNET_OCID"
$imageId     = "ocid1.image.oc1.YOUR_IMAGE_OCID"
$displayName = "my-instance"

# Your SSH public key string (contents of your .pub file)
$sshPublicKey = "ssh-rsa AAAA... your-key-name"

# Availability domains for your region (check Oracle Console > Compute > Instances > Create > Placement)
$ads = @(
    "YOUR-REGION-AD-1",
    "YOUR-REGION-AD-2",
    "YOUR-REGION-AD-3"
)

# Shape config — 1 OCPU / 6GB is the Always Free maximum for A1.Flex
$shapeConfig = '{"ocpus": 1, "memoryInGBs": 6}'

# Seconds to wait between full AD rotation attempts
$retryIntervalSeconds = 60

# ---- END CONFIG --------------------------------------------

$shape      = "VM.Standard.A1.Flex"
$sshKeyPath = "$env:TEMP\oci_retry_ssh.pub"
Set-Content -Path $sshKeyPath -Value $sshPublicKey

$attempt = 0

Write-Host "Oracle A1.Flex Retry Script" -ForegroundColor Cyan
Write-Host "Trying $($ads.Count) ADs every ${retryIntervalSeconds}s until capacity is available..." -ForegroundColor Cyan
Write-Host "Press Ctrl+C to stop.`n" -ForegroundColor Yellow

while ($true) {
    foreach ($ad in $ads) {
        $attempt++
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Write-Host "[$timestamp] Attempt $attempt - AD: $ad" -ForegroundColor Gray

        $result = oci compute instance launch `
            --availability-domain $ad `
            --compartment-id $tenancyId `
            --display-name $displayName `
            --image-id $imageId `
            --shape $shape `
            --shape-config $shapeConfig `
            --subnet-id $subnetId `
            --assign-public-ip true `
            --ssh-authorized-keys-file $sshKeyPath `
            2>&1

        if ($LASTEXITCODE -eq 0) {
            Write-Host "`n[SUCCESS] Instance created!" -ForegroundColor Green
            Write-Host "Go to Oracle Console > Compute > Instances to find your public IP." -ForegroundColor Green
            Remove-Item $sshKeyPath -Force
            exit 0
        } else {
            $errText = ($result | Out-String).Trim()
            if ($errText -match "Out of host capacity") {
                Write-Host "  No capacity in $ad" -ForegroundColor Red
            } elseif ($errText -match "LimitExceeded") {
                Write-Host "  Limit exceeded — you may already have a running Always Free instance" -ForegroundColor Yellow
                exit 1
            } else {
                Write-Host "  Error: $($errText.Split("`n")[0])" -ForegroundColor Red
            }
        }

        Start-Sleep -Seconds 5
    }

    Write-Host "  All ADs exhausted. Waiting ${retryIntervalSeconds}s...`n" -ForegroundColor Yellow
    Start-Sleep -Seconds $retryIntervalSeconds
}
