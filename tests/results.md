# Matching test results

Run with `pwsh -File engine/Invoke-MatchingTests.ps1`. 75 passed, 0 failed, 75 cases.

| File | Case | Kind | Expected match | Actual match | Result | Detail |
|---|---|---|---|---|---|---|
| aib-product-prompts | aib-01 | positive | True | True | PASS | facets [model,product] via R-MODEL+R-PRODUCT |
| aib-product-prompts | aib-02 | near_miss | False | False | PASS |  |
| aib-product-prompts | aib-03 | near_miss | False | False | PASS |  |
| engine-guards | guard-01 | near_miss | False | False | PASS |  |
| engine-guards | guard-02 | positive | True | True | PASS |  |
| engine-guards | guard-03 | positive | True | True | PASS |  |
| estate-connector-without-operations | noop-01 | positive | True | True | PASS | facets [connector] via R-CONNECTOR |
| estate-gone-assets | gone-01 | positive | True | True | PASS | facets [connector] via R-CONNECTOR |
| estate-gone-assets | gone-02 | near_miss | False | False | PASS |  |
| inventory-agent-knowledge | knowledge-01 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| inventory-agent-knowledge | knowledge-02 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| inventory-agent-knowledge | knowledge-03 | near_miss | False | False | PASS |  |
| inventory-agent-knowledge | knowledge-04 | near_miss | False | False | PASS |  |
| inventory-agent-knowledge | knowledge-05 | near_miss | False | False | PASS |  |
| mc1548034-third-party-connections | thirdparty-01 | positive | True | True | PASS | facets [capability,harness,product] via R-CAPABILITY+R-HARNESS+R-PRODUCT |
| mc1548034-third-party-connections | thirdparty-02 | near_miss | False | False | PASS |  |
| mc1548034-third-party-connections | thirdparty-03 | near_miss | False | False | PASS |  |
| mc1550533-scheduled-prompts | schedprompt-01 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| mc1550533-scheduled-prompts | schedprompt-02 | near_miss | False | False | PASS |  |
| mc1550533-scheduled-prompts | schedprompt-03 | near_miss | False | False | PASS |  |
| mc1551122-sharepoint-tempauth | tempauth-01 | positive | True | True | PASS | facets [capability,connector,product] via R-CAPABILITY+R-CONNECTOR+R-PRODUCT |
| mc1551122-sharepoint-tempauth | tempauth-02 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| mc1551122-sharepoint-tempauth | tempauth-03 | near_miss | False | False | PASS |  |
| mc1551122-sharepoint-tempauth | tempauth-04 | near_miss | False | False | PASS |  |
| mc1551122-sharepoint-tempauth | tempauth-05 | near_miss | False | False | PASS |  |
| mc1557509-service-principal-auth | spauth-01 | positive | True | True | PASS | facets [auth_mode,product] via R-AUTHMODE+R-PRODUCT |
| mc1557509-service-principal-auth | spauth-02 | near_miss | False | False | PASS |  |
| mc1557509-service-principal-auth | spauth-03 | near_miss | False | False | PASS |  |
| mc1557509-service-principal-auth | spauth-04 | near_miss | False | False | PASS |  |
| mc1557509-service-principal-auth | spauth-05 | near_miss | False | False | PASS |  |
| mc1557754-copilot-credits-absent | credits-01 | positive | True | True | PASS | facets [setting] via R-SETTING |
| mc1557754-copilot-credits-absent | credits-02 | near_miss | False | False | PASS |  |
| mc1558033-copilot-credits-present | credits-03 | near_miss | False | False | PASS |  |
| ml-csm-claude-sonnet-4-6 | mdl-01 | positive | True | True | PASS | facets [harness,model,resource_type] via R-HARNESS+R-MODEL+R-RTYPE |
| ml-csm-claude-sonnet-4-6 | mdl-02 | near_miss | False | False | PASS |  |
| ml-csm-claude-sonnet-4-6 | mdl-03 | near_miss | False | False | PASS |  |
| ml-csm-claude-sonnet-4-6 | mdl-04 | near_miss | False | False | PASS |  |
| ml-csm-claude-sonnet-4-6 | mdl-05 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-01 | positive | True | True | PASS | facets [model,resource_type] via R-MODEL+R-RTYPE |
| ml-pr-gpt-4-1-mini | prm-02 | positive | True | True | PASS | facets [model,resource_type] via R-MODEL+R-RTYPE |
| ml-pr-gpt-4-1-mini | prm-03 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-04 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-05 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-07 | positive | True | True | PASS | facets [model,resource_type] via R-MODEL+R-RTYPE |
| ml-pr-gpt-4-1-mini | prm-08 | positive | True | True | PASS | facets [model,resource_type] via R-MODEL+R-RTYPE |
| ml-pr-gpt-4-1-mini | prm-06 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-09 | positive | True | True | PASS | facets [capability,model] via R-CAPABILITY+R-MODEL |
| ml-pr-gpt-4-1-mini | prm-10 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-11 | positive | True | True | PASS | facets [capability,model] via R-CAPABILITY+R-MODEL |
| ml-pr-gpt-4-1-mini | prm-12 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-13 | near_miss | False | False | PASS |  |
| ml-pr-gpt-4-1-mini | prm-14 | positive | True | True | PASS | facets [capability,model] via R-CAPABILITY+R-MODEL |
| ml-pr-gpt-4-1-mini | prm-15 | near_miss | False | False | PASS |  |
| pp-changes-teams-environments | teams-01 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-teams-environments | teams-02 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-teams-environments | teams-03 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-teams-environments | teams-04 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-teams-environments | teams-05 | near_miss | False | False | PASS |  |
| pp-changes-teams-environments | teams-06 | near_miss | False | False | PASS |  |
| pp-changes-teams-environments | teams-07 | near_miss | False | False | PASS |  |
| pp-changes-teams-environments | teams-08 | near_miss | False | False | PASS |  |
| pp-changes-teams-environments | teams-09 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-unmanaged-developer-environments | udev-01 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-unmanaged-developer-environments | udev-02 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-unmanaged-developer-environments | udev-03 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-unmanaged-developer-environments | udev-04 | near_miss | False | False | PASS |  |
| pp-changes-unmanaged-developer-environments | udev-05 | near_miss | False | False | PASS |  |
| pp-changes-unmanaged-developer-environments | udev-06 | near_miss | False | False | PASS |  |
| pp-changes-unmanaged-developer-environments | udev-07 | near_miss | False | False | PASS |  |
| pp-changes-unmanaged-developer-environments | udev-08 | near_miss | False | False | PASS |  |
| pp-changes-unmanaged-developer-environments | udev-09 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| pp-changes-unmanaged-developer-environments | udev-10 | near_miss | False | False | PASS |  |
| rm570671-mcp-policies | mcp-01 | positive | True | True | PASS | facets [capability] via R-CAPABILITY |
| rm570671-mcp-policies | mcp-02 | near_miss | False | False | PASS |  |
| rm570671-mcp-policies | mcp-03 | near_miss | False | False | PASS |  |
