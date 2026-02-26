---
name: azure-subscription-daily-status
description: >
  Generate a comprehensive daily status report for Azure subscriptions covering health, cost, security, compliance, and resource inventory. USE FOR: daily status, subscription report, Azure health check, daily review, morning standup Azure update, subscription overview, operational status, Azure daily digest, what's happening in my subscription. DO NOT USE FOR: deploying resources (use azure-deploy), creating apps (use azure-prepare), deep cost optimization analysis (use azure-cost-optimization).
---

# Azure Subscription Daily Status

Generate a comprehensive daily status report for Azure subscriptions covering health, cost, security, compliance, and resource inventory.

## Instructions

When invoked, follow these steps in order to build the daily status report. Run independent checks in parallel where possible.

### Step 1: Identify Target Subscriptions

- Use the `azure-subscription_list` tool to list available subscriptions.
- If the user specified a subscription, use that one. Otherwise, use the default subscription.
- Record the subscription ID and display name for the report header.

### Step 2: Gather Data (run these in parallel)

#### 2a. Resource Group Inventory

- Use `azure-group_list` with the target subscription to list all resource groups.
- Count total resource groups.

#### 2b. Resource Health

- Use the `azure-resourcehealth` tool to check the availability status of resources in the subscription.
- Identify any resources with degraded or unavailable status.

#### 2c. Azure Advisor Recommendations

- Use the `azure-advisor` tool to retrieve active recommendations.
- Categorize by type: High Availability, Security, Performance, Cost, Operational Excellence.
- Highlight any new high-impact recommendations.

#### 2d. Service Health Events

- Use `azure-resourcehealth` to check for any active service health events, planned maintenance, or health advisories affecting the subscription.

#### 2e. Key Vault Expiration Check

- Use the `azure-keyvault` tool to list Key Vaults in the subscription.
- Check for secrets, keys, or certificates expiring within the next 30 days.

#### 2f. Recent Activity / Alerts

- Use `azure-monitor` to query for any active or recently fired alerts in the last 24 hours.
- Summarize alert severity distribution (Critical, Error, Warning, Informational).

### Step 3: Compile the Report

Format the output as a structured daily status report using the template below:

```
═══════════════════════════════════════════════════════════════
  AZURE SUBSCRIPTION DAILY STATUS REPORT
  Date: <current date>
  Subscription: <name> (<subscription ID>)
═══════════════════════════════════════════════════════════════

📊 SUMMARY
──────────────────────────────────────────────────────────────
  Overall Health:    🟢 Healthy / 🟡 Degraded / 🔴 Unhealthy
  Resource Groups:   <count>
  Active Alerts:     <count> (🔴 <critical> | 🟠 <error> | 🟡 <warning>)
  Advisor Findings:  <count> recommendations
  Expiring Secrets:  <count> within 30 days

🏥 RESOURCE HEALTH
──────────────────────────────────────────────────────────────
  <List any degraded/unavailable resources, or "All resources healthy">

⚠️  ACTIVE ALERTS (Last 24h)
──────────────────────────────────────────────────────────────
  <List active/recent alerts by severity, or "No active alerts">

📋 ADVISOR RECOMMENDATIONS
──────────────────────────────────────────────────────────────
  High Availability: <count>
  Security:          <count>
  Performance:       <count>
  Cost:              <count>
  Operational:       <count>
  <List high-impact items>

🔑 KEY VAULT STATUS
──────────────────────────────────────────────────────────────
  Vaults: <count>
  Expiring soon: <list any secrets/keys/certs expiring within 30 days>

🔧 SERVICE HEALTH
──────────────────────────────────────────────────────────────
  Active Incidents:      <count or "None">
  Planned Maintenance:   <count or "None">
  Health Advisories:     <count or "None">

═══════════════════════════════════════════════════════════════
  Report generated at <timestamp>
═══════════════════════════════════════════════════════════════
```

### Step 4: Actionable Items

After the report, list the top 5 recommended actions, prioritized by severity:

1. **[CRITICAL]** items requiring immediate attention
2. **[HIGH]** items to address today
3. **[MEDIUM]** items to plan for this week
4. **[LOW]** items for backlog

### Error Handling

- If a specific check fails (e.g., permission denied), note it in the report section with `⚠️ Unable to retrieve — <reason>` and continue with remaining checks.
- Never skip the entire report due to a single failed check.
- If no subscription is accessible, inform the user and suggest running `az login`.

## Tools Used

- `azure-subscription_list` — List subscriptions
- `azure-group_list` — List resource groups
- `azure-resourcehealth` — Resource health and service health events
- `azure-advisor` — Advisor recommendations
- `azure-keyvault` — Key Vault status and expiration checks
- `azure-monitor` — Alerts and monitoring data
