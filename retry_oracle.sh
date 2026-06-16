#!/bin/bash
# ============================================================
# Oracle Cloud A1.Flex Instance Creation Retry Script
# For Linux / macOS (bash)
# ============================================================
# Fill in the CONFIG section below with your own values,
# then run:
#   chmod +x retry_oracle.sh
#   ./retry_oracle.sh
# ============================================================

# ---- CONFIG (edit these) -----------------------------------

TENANCY_ID="ocid1.tenancy.oc1..YOUR_TENANCY_OCID"
SUBNET_ID="ocid1.subnet.oc1.YOUR_SUBNET_OCID"
IMAGE_ID="ocid1.image.oc1.YOUR_IMAGE_OCID"
DISPLAY_NAME="my-instance"
SSH_KEY_PATH="$HOME/.ssh/your-key.pub"

# Availability domains for your region
ADS=(
    "YOUR-REGION-AD-1"
    "YOUR-REGION-AD-2"
    "YOUR-REGION-AD-3"
)

SHAPE="VM.Standard.A1.Flex"
SHAPE_CONFIG='{"ocpus": 1, "memoryInGBs": 6}'
RETRY_INTERVAL=60

# ---- END CONFIG --------------------------------------------

attempt=0

echo -e "\033[0;36mOracle A1.Flex Retry Script\033[0m"
echo -e "\033[0;36mTrying ${#ADS[@]} ADs every ${RETRY_INTERVAL}s...\033[0m"
echo -e "\033[0;33mPress Ctrl+C to stop.\033[0m\n"

while true; do
    for ad in "${ADS[@]}"; do
        attempt=$((attempt + 1))
        timestamp=$(date '+%Y-%m-%d %H:%M:%S')
        echo "[$timestamp] Attempt $attempt - AD: $ad"

        result=$(oci compute instance launch \
            --availability-domain "$ad" \
            --compartment-id "$TENANCY_ID" \
            --display-name "$DISPLAY_NAME" \
            --image-id "$IMAGE_ID" \
            --shape "$SHAPE" \
            --shape-config "$SHAPE_CONFIG" \
            --subnet-id "$SUBNET_ID" \
            --assign-public-ip true \
            --ssh-authorized-keys-file "$SSH_KEY_PATH" \
            2>&1)

        if [ $? -eq 0 ]; then
            echo -e "\n\033[0;32m[SUCCESS] Instance created!\033[0m"
            echo -e "\033[0;32mGo to Oracle Console > Compute > Instances to find your public IP.\033[0m"
            exit 0
        else
            if echo "$result" | grep -q "Out of host capacity"; then
                echo -e "  \033[0;31mNo capacity in $ad\033[0m"
            elif echo "$result" | grep -q "LimitExceeded"; then
                echo -e "  \033[0;33mLimit exceeded — you may already have a running Always Free instance\033[0m"
                exit 1
            else
                echo -e "  \033[0;31mError: $(echo "$result" | head -1)\033[0m"
            fi
        fi

        sleep 5
    done

    echo -e "  \033[0;33mAll ADs exhausted. Waiting ${RETRY_INTERVAL}s...\033[0m\n"
    sleep $RETRY_INTERVAL
done
