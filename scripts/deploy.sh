#!/usr/bin/env bash
# One shot setup: deploy, assign permissions, run tests, load fictional sample data.
# Usage: ./scripts/deploy.sh <org alias>
set -euo pipefail
ORG="${1:-speed-to-lead}"
sf project deploy start --source-dir force-app --target-org "$ORG" --test-level RunSpecifiedTests \
  --tests LeadRoutingServiceTest --tests FirstResponseTrackingTest --tests SpeedToLeadEscalationJobTest \
  --tests SpeedToLeadDashboardControllerTest --tests SpeedToLeadSettingsTest --wait 30
sf org assign permset --name Speed_To_Lead_Admin --target-org "$ORG" || true
sf apex run test --target-org "$ORG" --class-names LeadRoutingServiceTest --class-names FirstResponseTrackingTest \
  --class-names SpeedToLeadEscalationJobTest --class-names SpeedToLeadDashboardControllerTest \
  --class-names SpeedToLeadSettingsTest --code-coverage --result-format human --wait 30
sf apex run --file scripts/apex/load-sample-data.apex --target-org "$ORG"
sf apex run --file scripts/apex/schedule-escalation.apex --target-org "$ORG" || echo "Escalation job already scheduled."
echo "Done. Open the Speed to Lead app: sf org open --target-org $ORG --path lightning/n/Speed_to_Lead_Dashboard"
