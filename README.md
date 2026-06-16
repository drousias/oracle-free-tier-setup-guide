# Oracle Cloud Always Free A1.Flex — Setup Guide & Retry Scripts

A practical guide to provisioning an Oracle Cloud Always Free ARM instance (VM.Standard.A1.Flex), including automated retry scripts for the capacity problem that affects most new accounts.

## The Problem

Oracle's Always Free tier includes up to 4 ARM (Ampere A1) OCPUs and 24GB RAM — genuinely free, permanently. However, popular regions (Frankfurt, London, Amsterdam) are frequently at capacity. When you try to create an instance you get:

> *Out of host capacity for the selected shape in this availability domain.*

This is not a quota or account issue — it is a physical capacity constraint. Capacity becomes available unpredictably when other users delete their instances. Manual retries almost always miss the window; an automated script running every 60 seconds catches it reliably.

---

## Prerequisites

- Oracle Cloud account (free at [cloud.oracle.com](https://cloud.oracle.com))
- OCI CLI installed ([installation guide](https://docs.oracle.com/en-us/iaas/Content/API/SDKDocs/cliinstall.htm))
- OCI CLI configured with your API key (`oci iam region list` should return results)

---

## Step 1 — Create the VCN

Do not create the VCN inline during instance creation — use the wizard for correct public subnet configuration.

1. Go to **Networking → Virtual Cloud Networks**
2. Click **Start VCN Wizard**
3. Select **Create VCN with Internet Connectivity**
4. Name it (e.g. `my-vcn`), leave defaults, click through and create
5. Note the **Subnet OCID** of the public subnet created — you will need it

---

## Step 2 — Get Required OCIDs

You need four values before running the script.

**Tenancy OCID**
Profile menu (top right) → Tenancy → copy OCID

**Subnet OCID**
Networking → Virtual Cloud Networks → your VCN → Subnets → public subnet → copy OCID

**Image OCID** (Ubuntu 22.04 aarch64 for your region)
```bash
oci compute image list \
  --compartment-id YOUR_TENANCY_OCID \
  --operating-system "Canonical Ubuntu" \
  --operating-system-version "22.04" \
  --shape "VM.Standard.A1.Flex" \
  --query "data[0].id" \
  --raw-output
```

**Availability Domain names**
Compute → Instances → Create Instance → Placement section. Note all AD names exactly (e.g. `iSui:EU-FRANKFURT-1-AD-1`).

---

## Step 3 — Configure and Run the Retry Script

### Windows (PowerShell)

1. Open `retry_oracle.ps1`
2. Fill in the CONFIG section at the top with your values
3. Run:
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\retry_oracle.ps1
```

### Linux / macOS (bash)

1. Open `retry_oracle.sh`
2. Fill in the CONFIG section at the top with your values
3. Run:
```bash
chmod +x retry_oracle.sh
./retry_oracle.sh
```

The script tries all availability domains in rotation every 60 seconds. When capacity becomes available it claims it immediately and exits with a success message.

---

## Step 4 — After the Instance is Created

1. Go to **Compute → Instances** in the console
2. Note the **Public IP address**
3. SSH in:
```bash
ssh -i /path/to/private-key.key ubuntu@YOUR_PUBLIC_IP
```

### Fix the Ubuntu firewall (Oracle blocks ports by default)
```bash
sudo iptables -I INPUT -p tcp --dport 80 -j ACCEPT
sudo iptables -I INPUT -p tcp --dport 443 -j ACCEPT
sudo iptables -I INPUT -p tcp --dport 3000 -j ACCEPT
sudo netfilter-persistent save
```

### Add swap (recommended for 1GB RAM instances)
```bash
sudo fallocate -l 1G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

### Install Node.js 20
```bash
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs
```

### Install PM2 (keep your app running on reboot)
```bash
sudo npm install -g pm2
pm2 start server.js --name my-app
pm2 save
pm2 startup
# Run the command PM2 outputs
```

---

## Timing Tips

- **Best window**: 2am–6am local time in your chosen region — overnight deletions, lowest competition
- **Typical wait with script**: 12–48 hours in Frankfurt; less in less popular regions
- **Alternative regions**: Stockholm, Marseille, and Milan tend to have more available capacity than Frankfurt or London
- If you have not succeeded after 48–72 hours, consider `VM.Standard.E2.1.Micro` (x86, 1GB RAM, always available, also Always Free) as a fallback

---

## Always Free Limits

| Resource | Always Free Allowance |
|---|---|
| A1.Flex ARM compute | Up to 4 OCPUs + 24GB RAM total |
| AMD E2.1.Micro | 2 instances |
| Block storage | 200GB total |
| Outbound data | 10TB/month |
| Object storage | 10GB |

Once created, Always Free instances are permanent — Oracle cannot reclaim them or charge you for them.

---

## Author

Alexandros Drousiotis  
University of Cyprus - KIOS CoE  
[GitHub](https://github.com/drousias) · [LinkedIn](www.linkedin.com/in/drousiotis-alexandros)
