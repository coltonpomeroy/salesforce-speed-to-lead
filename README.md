# Brokerage Speed to Lead for Salesforce

Route every inbound real estate lead to the right agent the moment it arrives, time how long it takes a human to respond, and escalate the ones nobody has touched.

Built by Sooner Tech Solutions, https://soonertechsolutions.com

![CI](https://github.com/coltonpomeroy/salesforce-speed-to-lead/actions/workflows/ci.yml/badge.svg)

> All agents, leads, and numbers in this repo, its scripts, and its screenshots are **fictional sample data** created for the demo.

![Speed to Lead dashboard showing fictional sample data](docs/screenshots/dashboard.png)

*The Speed to Lead dashboard in a Developer Edition org, loaded with the fictional sample data script.*

![Speed to Lead panel on a fictional sample lead record](docs/screenshots/lead-record.png)

*The Speed to Lead panel on Sample Lead 72 (fictional sample data), with a 3 minute first response. This screenshot is from a shared demo org, so the Lead Score card from the [AI Lead Scoring](https://github.com/coltonpomeroy/salesforce-agentforce-lead-scoring) demo also appears in the sidebar.*

## What it does

| Feature | How it works |
| --- | --- |
| **Lead capture fields** | Adds `Lead Channel` (Web Form, Phone Call, Portal, Referral, Open House), `Lead Intent` (Buy, Sell, Rent, Invest) and `Inbound At` to the standard Lead, so web forms, call tracking and Zillow style portals all land in one place. |
| **Rule based routing** | `Lead_Routing_Rule__mdt` records pick a team by channel, intent and ZIP prefix. Example: buyers in 73116 go to the Luxury team, sellers go to Listings. Admins change rules in Setup with no code. |
| **Round robin** | Inside the team, the agent who has waited longest gets the next lead. The rotation is persisted on `Agent__c` and rows are locked with `FOR UPDATE`, so it stays fair across transactions and bulk loads (tested with 200 leads at once). |
| **Speed to lead timer** | The first logged call, email or task on the lead, or the first status change out of "Open - Not Contacted", stamps `First Response At`. `Minutes To Respond` is a formula. |
| **Escalation alerts** | A scheduled batch job checks every 5 minutes. Leads with no response after the threshold in `Speed_To_Lead_Setting__mdt` (default 10 minutes) get flagged, a high priority task, and a Salesforce bell notification to the assigned agent. |
| **Lead record page** | A Lightning record page for Lead (set as the org default) with a Speed to Lead panel: a response badge (answered fast, waiting, or escalated) plus the routing and timer fields. The Lead layout also gets a "Speed to Lead" section that shows channel, intent, assigned agent, routing rule, inbound and first response times, minutes to respond, and escalation status. |
| **Dashboard** | A Lightning Web Component on the **Speed to Lead** app page shows the median and average response time, percent answered fast, by agent and by source, plus the leads still waiting right now. |

## Architecture

```mermaid
flowchart LR
    subgraph Sources
        WF[Web form]
        PC[Phone call]
        PT[Listing portal]
    end
    WF & PC & PT --> L[(Lead)]
    L -- before insert --> LT[LeadTrigger]
    LT --> RS[LeadRoutingService]
    RR[[Lead_Routing_Rule__mdt]] --> RS
    RS -- pick team, then round robin --> AG[(Agent__c)]
    RS -- Assigned Agent, Owner --> L
    T[(Task: call or email)] -- after insert --> TT[TaskTrigger]
    TT -- First Response At --> L
    LT -- status change --> L
    SCH((Every 5 min)) --> EJ[SpeedToLeadEscalationJob]
    ST[[Speed_To_Lead_Setting__mdt]] --> EJ
    EJ -- no response past threshold --> ESC[Escalated flag + high priority Task + bell alert]
    L --> DC[SpeedToLeadDashboardController]
    DC --> LWC[speedToLeadDashboard LWC on the Speed to Lead app page]
```

### What is in the box

```
force-app/main/default
  applications/   Speed to Lead Lightning app
  classes/        LeadRoutingService, LeadTriggerHandler, TaskTriggerHandler,
                  SpeedToLeadEscalationJob, SpeedToLeadDashboardController,
                  SpeedToLeadSettings, plus tests and a test data factory
  customMetadata/ Default settings and four example routing rules
  flexipages/     Speed to Lead Dashboard app page
  layouts/        Lead Layout with a Speed to Lead section
  objects/Lead/   sets the Speed to Lead record page as the Lead view
  lwc/            speedToLeadDashboard and speedToLeadPanel (with Jest tests)
  notificationtypes/  Speed to Lead Escalation bell alert
  objects/        Agent__c, Lead fields, two custom metadata types
  permissionsets/ Speed_To_Lead_Admin
  triggers/       LeadTrigger, TaskTrigger
scripts/
  deploy.sh                     deploy, test, assign permissions, load sample data
  apex/load-sample-data.apex    fictional sample agents and leads
  apex/remove-sample-data.apex
  apex/schedule-escalation.apex
```

## Setup with the sf CLI

Requirements: [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) and a Developer Edition, sandbox, or scratch org.

```bash
git clone https://github.com/coltonpomeroy/salesforce-speed-to-lead.git
cd salesforce-speed-to-lead

# 1. Log in (opens a browser)
sf org login web --alias speed-to-lead --set-default
#    For a My Domain or sandbox add: --instance-url https://yourdomain.my.salesforce.com

# 2. Deploy, run tests, assign the permission set, load sample data, schedule escalations
./scripts/deploy.sh speed-to-lead

# 3. Open the dashboard
sf org open --target-org speed-to-lead --path lightning/n/Speed_to_Lead_Dashboard
```

Note: the included Lead layout replaces the org's default `Lead Layout`, and `objects/Lead/Lead.object-meta.xml` makes the Speed to Lead record page the default Lead view. If your org has customized it, remove `force-app/main/default/layouts` before deploying and add the fields by hand.

Prefer the steps one by one?

```bash
sf project deploy start --source-dir force-app --target-org speed-to-lead
sf org assign permset --name Speed_To_Lead_Admin --target-org speed-to-lead
sf apex run test --target-org speed-to-lead --code-coverage --result-format human --wait 30
sf apex run --file scripts/apex/load-sample-data.apex --target-org speed-to-lead
sf apex run --file scripts/apex/schedule-escalation.apex --target-org speed-to-lead
```

### Configure

* **Escalation threshold and fast response target:** Setup, Custom Metadata Types, Speed to Lead Setting, `Default`. Change `Escalation Minutes` (default 10) or `Fast Response Minutes` (default 5). Routing and escalation each have an on or off switch.
* **Routing rules:** Setup, Custom Metadata Types, Lead Routing Rule. Blank criteria match anything, lower `Sort Order` wins, and the matching rule's `Team` is used. If that team has no active agents, the lead falls back to round robin across everyone.
* **Agents:** add `Real Estate Agent` records in the app. Link `Salesforce User` to make routed leads owned by that user and send them the bell alert.

### Redeploying after the job is scheduled

Salesforce blocks deploying a class that has scheduled jobs pending. Either abort the `Speed to Lead escalation` jobs in Setup, Scheduled Jobs before you redeploy, or turn on Setup, Deployment Settings, "Allow deployments of components when corresponding Apex jobs are pending".

## Tests

* Apex: 18 tests in 5 classes (100% passing, 93% org wide coverage on the demo org) cover routing rules, round robin fairness, bulk inserts of 200 leads, the empty team fallback, first response stamping from tasks and status changes, escalation (stale vs fresh vs answered), scheduling, and the dashboard math (median, average, percent fast).
* LWC: Jest tests for the dashboard render, empty state, and error state.

```bash
npm install
npm run test:unit    # LWC Jest tests
npm run lint:apex    # Apex parse and format check
```

## Screenshots

All screenshots show fictional sample data from the demo org.

- [Dashboard](docs/screenshots/dashboard.png): median and average response time, share answered fast, waiting leads, and breakdowns by agent and by source.
- [Lead record](docs/screenshots/lead-record.png): the Speed to Lead panel on Sample Lead 72, with routing, timer, and a response badge.

## More Sooner Tech Salesforce demos

These three apps are standalone SFDX projects. They can run in the same Developer Edition org, and each has its own repo, tests, and clearly labeled fictional sample data.

- **Brokerage Speed to Lead** (this repo): Routes inbound real estate leads to the right agent, times first response, and escalates the ones nobody has touched.
- [Nonprofit Volunteer and Donor Hub](https://github.com/coltonpomeroy/salesforce-nonprofit-volunteer-donor): Shift capacity and waitlists, volunteer hour rollups, gifts and recurring gifts, and donor status. No NPSP required.
- [AI Lead Scoring with Agentforce](https://github.com/coltonpomeroy/salesforce-agentforce-lead-scoring): Explainable rule based scores, AI explanations and first touch drafts, and Agentforce agent actions.

## Want this in your brokerage?

Sooner Tech Solutions builds lead response systems for real estate teams. Reach out at https://soonertechsolutions.com.

## License

[MIT](LICENSE). Built by Sooner Tech Solutions, https://soonertechsolutions.com
