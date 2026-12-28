// ---------------- Type Definitions which can be imported from ./RuntimeTypes -------------------------
export interface TableRegistrations extends BaseTableRegistrations {
    "crdr_assessment": crdr_assessment,
    "crdr_asset": crdr_asset,
    "crdr_assetfingerprint": crdr_assetfingerprint,
    "crdr_collectionrun": crdr_collectionrun,
    "crdr_config": crdr_config,
    "crdr_decision": crdr_decision,
    "crdr_exposure": crdr_exposure,
    "crdr_feed": crdr_feed,
    "crdr_signal": crdr_signal,
    "crdr_signalfingerprint": crdr_signalfingerprint,
    "crdr_solution": crdr_solution,
    "crdr_solutionmember": crdr_solutionmember,
    "crdr_sourcestatus": crdr_sourcestatus,
    "crdr_subscription": crdr_subscription,
}
export interface EnumRegistrations extends BaseEnumRegistrations {
    "crdr_assessment-crdr_actionbonus": crdr_assessment_crdr_actionbonus,
    "crdr_assessment-crdr_earlierimpact": crdr_assessment_crdr_earlierimpact,
    "crdr_assessment-crdr_estateimpact": crdr_assessment_crdr_estateimpact,
    "crdr_assessment-crdr_genericimpact": crdr_assessment_crdr_genericimpact,
    "crdr_assessment-crdr_nature": crdr_assessment_crdr_nature,
    "crdr_assessment-crdr_overrideimpact": crdr_assessment_crdr_overrideimpact,
    "crdr_assessment-crdr_productionbonus": crdr_assessment_crdr_productionbonus,
    "crdr_assessment-crdr_source": crdr_assessment_crdr_source,
    "crdr_assessment-statecode": crdr_assessment_statecode,
    "crdr_assessment-statuscode": crdr_assessment_statuscode,
    "crdr_asset-crdr_criticality": crdr_asset_crdr_criticality,
    "crdr_asset-crdr_environmenttype": crdr_asset_crdr_environmenttype,
    "crdr_asset-crdr_managed": crdr_asset_crdr_managed,
    "crdr_asset-crdr_microsoftsystem": crdr_asset_crdr_microsoftsystem,
    "crdr_asset-crdr_source": crdr_asset_crdr_source,
    "crdr_asset-statecode": crdr_asset_statecode,
    "crdr_asset-statuscode": crdr_asset_statuscode,
    "crdr_assetfingerprint-crdr_facet": crdr_assetfingerprint_crdr_facet,
    "crdr_assetfingerprint-statecode": crdr_assetfingerprint_statecode,
    "crdr_assetfingerprint-statuscode": crdr_assetfingerprint_statuscode,
    "crdr_collectionrun-crdr_accesstier": crdr_collectionrun_crdr_accesstier,
    "crdr_collectionrun-statecode": crdr_collectionrun_statecode,
    "crdr_collectionrun-statuscode": crdr_collectionrun_statuscode,
    "crdr_config-statecode": crdr_config_statecode,
    "crdr_config-statuscode": crdr_config_statuscode,
    "crdr_decision-crdr_kind": crdr_decision_crdr_kind,
    "crdr_decision-crdr_reason": crdr_decision_crdr_reason,
    "crdr_decision-crdr_source": crdr_decision_crdr_source,
    "crdr_decision-statecode": crdr_decision_statecode,
    "crdr_decision-statuscode": crdr_decision_statuscode,
    "crdr_exposure-crdr_source": crdr_exposure_crdr_source,
    "crdr_exposure-crdr_status": crdr_exposure_crdr_status,
    "crdr_exposure-statecode": crdr_exposure_statecode,
    "crdr_exposure-statuscode": crdr_exposure_statuscode,
    "crdr_feed-crdr_active": crdr_feed_crdr_active,
    "crdr_feed-crdr_horizonrule": crdr_feed_crdr_horizonrule,
    "crdr_feed-crdr_kind": crdr_feed_crdr_kind,
    "crdr_feed-crdr_unrated": crdr_feed_crdr_unrated,
    "crdr_feed-statecode": crdr_feed_statecode,
    "crdr_feed-statuscode": crdr_feed_statuscode,
    "crdr_signal-crdr_actionrequired": crdr_signal_crdr_actionrequired,
    "crdr_signal-crdr_genericimpact": crdr_signal_crdr_genericimpact,
    "crdr_signal-crdr_horizon": crdr_signal_crdr_horizon,
    "crdr_signal-crdr_impacttype": crdr_signal_crdr_impacttype,
    "crdr_signal-crdr_nature": crdr_signal_crdr_nature,
    "crdr_signal-crdr_source": crdr_signal_crdr_source,
    "crdr_signal-crdr_watched": crdr_signal_crdr_watched,
    "crdr_signal-statecode": crdr_signal_statecode,
    "crdr_signal-statuscode": crdr_signal_statuscode,
    "crdr_signalfingerprint-crdr_extractedby": crdr_signalfingerprint_crdr_extractedby,
    "crdr_signalfingerprint-crdr_facet": crdr_signalfingerprint_crdr_facet,
    "crdr_signalfingerprint-crdr_status": crdr_signalfingerprint_crdr_status,
    "crdr_signalfingerprint-statecode": crdr_signalfingerprint_statecode,
    "crdr_signalfingerprint-statuscode": crdr_signalfingerprint_statuscode,
    "crdr_solution-crdr_managed": crdr_solution_crdr_managed,
    "crdr_solution-crdr_microsoft": crdr_solution_crdr_microsoft,
    "crdr_solution-crdr_source": crdr_solution_crdr_source,
    "crdr_solution-statecode": crdr_solution_statecode,
    "crdr_solution-statuscode": crdr_solution_statuscode,
    "crdr_solutionmember-crdr_source": crdr_solutionmember_crdr_source,
    "crdr_solutionmember-statecode": crdr_solutionmember_statecode,
    "crdr_solutionmember-statuscode": crdr_solutionmember_statuscode,
    "crdr_sourcestatus-crdr_stopped": crdr_sourcestatus_crdr_stopped,
    "crdr_sourcestatus-statecode": crdr_sourcestatus_statecode,
    "crdr_sourcestatus-statuscode": crdr_sourcestatus_statuscode,
    "crdr_subscription-crdr_enabled": crdr_subscription_crdr_enabled,
    "crdr_subscription-crdr_eventtype": crdr_subscription_crdr_eventtype,
    "crdr_subscription-crdr_filterminimpact": crdr_subscription_crdr_filterminimpact,
    "crdr_subscription-crdr_filternature": crdr_subscription_crdr_filternature,
    "crdr_subscription-crdr_writes": crdr_subscription_crdr_writes,
    "crdr_subscription-statecode": crdr_subscription_statecode,
    "crdr_subscription-statuscode": crdr_subscription_statuscode,
}
export type crdr_assessment = TableRow<{
    // Primary Key Column
    readonly crdr_assessmentid: string,
    crdr_actionbonus: crdr_assessment_crdr_actionbonus,
    crdr_affectedcount: number,
    crdr_assessedon: Date,
    crdr_earlieraction: string,
    crdr_earlierassessedon: Date,
    crdr_earlierimpact: crdr_assessment_crdr_earlierimpact,
    crdr_earlierrationale: string,
    crdr_earliersummary: string,
    crdr_estateimpact: crdr_assessment_crdr_estateimpact,
    crdr_exposuresummary: string,
    crdr_genericimpact: crdr_assessment_crdr_genericimpact,
    crdr_model: string,
    crdr_name: string,
    crdr_nature: crdr_assessment_crdr_nature,
    // Foreign Key Column
    readonly _crdr_overriddenby_value: `/systemuser(${string})`,
    readonly crdr_overriddenbyname: string,
    readonly crdr_overriddenbyyominame: string,
    crdr_overriddenon: Date,
    crdr_overrideimpact: crdr_assessment_crdr_overrideimpact,
    crdr_overridereason: string,
    crdr_productionbonus: crdr_assessment_crdr_productionbonus,
    crdr_rationale: string,
    crdr_recommendedaction: string,
    // Foreign Key Column
    _crdr_signal_value: `/crdr_signal(${string})`,
    readonly crdr_signalname: string,
    crdr_source: crdr_assessment_crdr_source,
    crdr_unknownenvcount: number,
    crdr_whoacts: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_assessment_statecode,
    statuscode: crdr_assessment_statuscode,
}>

export type crdr_asset = TableRow<{
    // Primary Key Column
    readonly crdr_assetid: string,
    crdr_collectedkey: string,
    crdr_componentid: string,
    crdr_criticality: crdr_asset_crdr_criticality,
    crdr_environmentid: string,
    crdr_environmentname: string,
    crdr_environmenttype: crdr_asset_crdr_environmenttype,
    crdr_gonesince: Date,
    crdr_lastmodified: Date,
    crdr_lastseen: Date,
    crdr_managed: crdr_asset_crdr_managed,
    crdr_microsoftsystem: crdr_asset_crdr_microsoftsystem,
    crdr_name: string,
    crdr_ownerkind: string,
    crdr_ownerobjectid: string,
    crdr_resourcetype: string,
    crdr_solutionuniquename: string,
    crdr_source: crdr_asset_crdr_source,
    crdr_sourceid: string,
    crdr_syntheticorg: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_asset_statecode,
    statuscode: crdr_asset_statuscode,
}>

export type crdr_assetfingerprint = TableRow<{
    // Primary Key Column
    readonly crdr_assetfingerprintid: string,
    // Foreign Key Column
    _crdr_asset_value: `/crdr_asset(${string})`,
    readonly crdr_assetname: string,
    crdr_evidence: string,
    crdr_facet: crdr_assetfingerprint_crdr_facet,
    crdr_name: string,
    crdr_value: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_assetfingerprint_statecode,
    statuscode: crdr_assetfingerprint_statuscode,
}>

export type crdr_collectionrun = TableRow<{
    // Primary Key Column
    readonly crdr_collectionrunid: string,
    crdr_accesstier: crdr_collectionrun_crdr_accesstier,
    crdr_collector: string,
    crdr_gaps: string,
    crdr_itemcount: number,
    crdr_name: string,
    crdr_startedon: Date,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_collectionrun_statecode,
    statuscode: crdr_collectionrun_statuscode,
}>

export type crdr_config = TableRow<{
    // Primary Key Column
    readonly crdr_configid: string,
    crdr_description: string,
    crdr_key: string,
    crdr_value: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_config_statecode,
    statuscode: crdr_config_statuscode,
}>

export type crdr_decision = TableRow<{
    // Primary Key Column
    readonly crdr_decisionid: string,
    // Foreign Key Column
    _crdr_assessment_value: `/crdr_assessment(${string})`,
    readonly crdr_assessmentname: string,
    crdr_assigneeid: string,
    crdr_assigneename: string,
    crdr_dueby: Date,
    // Foreign Key Column
    _crdr_exposure_value: `/crdr_exposure(${string})`,
    readonly crdr_exposurename: string,
    crdr_fromvalue: string,
    crdr_kind: crdr_decision_crdr_kind,
    crdr_name: string,
    crdr_note: string,
    crdr_reason: crdr_decision_crdr_reason,
    // Foreign Key Column
    _crdr_signal_value: `/crdr_signal(${string})`,
    readonly crdr_signalname: string,
    crdr_source: crdr_decision_crdr_source,
    crdr_tovalue: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_decision_statecode,
    statuscode: crdr_decision_statuscode,
}>

export type crdr_exposure = TableRow<{
    // Primary Key Column
    readonly crdr_exposureid: string,
    // Foreign Key Column
    _crdr_asset_value: `/crdr_asset(${string})`,
    readonly crdr_assetname: string,
    crdr_evidencetext: string,
    crdr_group: string,
    crdr_matchedfacets: string,
    crdr_name: string,
    crdr_rules: string,
    // Foreign Key Column
    _crdr_signal_value: `/crdr_signal(${string})`,
    readonly crdr_signalname: string,
    crdr_source: crdr_exposure_crdr_source,
    crdr_status: crdr_exposure_crdr_status,
    // Foreign Key Column
    readonly _crdr_tenantsetting_value: `/crdr_tenantsetting(${string})`,
    readonly crdr_tenantsettingname: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_exposure_statecode,
    statuscode: crdr_exposure_statuscode,
}>

export type crdr_feed = TableRow<{
    // Primary Key Column
    readonly crdr_feedid: string,
    crdr_active: crdr_feed_crdr_active,
    crdr_description: string,
    crdr_horizonrule: crdr_feed_crdr_horizonrule,
    crdr_key: string,
    crdr_kind: crdr_feed_crdr_kind,
    crdr_lastcheckedon: Date,
    crdr_lastinscope: number,
    crdr_lastmarker: string,
    crdr_name: string,
    crdr_products: string,
    crdr_profile: string,
    crdr_unrated: crdr_feed_crdr_unrated,
    crdr_url: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_feed_statecode,
    statuscode: crdr_feed_statuscode,
}>

export type crdr_signal = TableRow<{
    // Primary Key Column
    readonly crdr_signalid: string,
    crdr_actionrequired: crdr_signal_crdr_actionrequired,
    crdr_audience: string,
    crdr_confidencelabel: string,
    crdr_datelabel: string,
    crdr_externalid: string,
    // Foreign Key Column
    _crdr_feed_value: `/crdr_feed(${string})`,
    readonly crdr_feedname: string,
    crdr_fingerprintedon: Date,
    crdr_firstseen: Date,
    crdr_genericimpact: crdr_signal_crdr_genericimpact,
    crdr_horizon: crdr_signal_crdr_horizon,
    crdr_impacttype: crdr_signal_crdr_impacttype,
    crdr_jurisdiction: string,
    crdr_keydate: Date,
    crdr_lastchanged: Date,
    crdr_nature: crdr_signal_crdr_nature,
    crdr_opportunity: string,
    crdr_plannertaskid: string,
    crdr_products: string,
    crdr_ratedon: Date,
    crdr_ratingconfidence: string,
    crdr_risk: string,
    crdr_sectors: string,
    crdr_source: crdr_signal_crdr_source,
    crdr_summary: string,
    crdr_summarytext: string,
    crdr_textdate: Date,
    crdr_textdatesource: string,
    crdr_theme: string,
    crdr_title: string,
    crdr_url: string,
    // Foreign Key Column
    readonly _crdr_watch_value: `/crdr_watch(${string})`,
    crdr_watched: crdr_signal_crdr_watched,
    crdr_watchedon: Date,
    readonly crdr_watchname: string,
    crdr_whoacts: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_signal_statecode,
    statuscode: crdr_signal_statuscode,
}>

export type crdr_signalfingerprint = TableRow<{
    // Primary Key Column
    readonly crdr_signalfingerprintid: string,
    crdr_confidence: number,
    crdr_extractedby: crdr_signalfingerprint_crdr_extractedby,
    crdr_facet: crdr_signalfingerprint_crdr_facet,
    crdr_group: string,
    crdr_name: string,
    crdr_reason: string,
    // Foreign Key Column
    readonly _crdr_reviewedby_value: `/systemuser(${string})`,
    readonly crdr_reviewedbyname: string,
    readonly crdr_reviewedbyyominame: string,
    // Foreign Key Column
    _crdr_signal_value: `/crdr_signal(${string})`,
    readonly crdr_signalname: string,
    crdr_status: crdr_signalfingerprint_crdr_status,
    crdr_value: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_signalfingerprint_statecode,
    statuscode: crdr_signalfingerprint_statuscode,
}>

export type crdr_solution = TableRow<{
    // Primary Key Column
    readonly crdr_solutionid: string,
    crdr_environmentid: string,
    crdr_environmentname: string,
    crdr_managed: crdr_solution_crdr_managed,
    crdr_microsoft: crdr_solution_crdr_microsoft,
    crdr_name: string,
    crdr_publisher: string,
    crdr_source: crdr_solution_crdr_source,
    crdr_syntheticorg: string,
    crdr_uniquename: string,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_solution_statecode,
    statuscode: crdr_solution_statuscode,
}>

export type crdr_solutionmember = TableRow<{
    // Primary Key Column
    readonly crdr_solutionmemberid: string,
    // Foreign Key Column
    _crdr_asset_value: `/crdr_asset(${string})`,
    readonly crdr_assetname: string,
    crdr_name: string,
    // Foreign Key Column
    _crdr_solution_value: `/crdr_solution(${string})`,
    readonly crdr_solutionname: string,
    crdr_source: crdr_solutionmember_crdr_source,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_solutionmember_statecode,
    statuscode: crdr_solutionmember_statuscode,
}>

export type crdr_sourcestatus = TableRow<{
    // Primary Key Column
    readonly crdr_sourcestatusid: string,
    crdr_firstwatched: Date,
    crdr_lastchecked: Date,
    crdr_lastgoodrun: Date,
    crdr_lastreported: Date,
    crdr_latesterror: string,
    crdr_name: string,
    crdr_source: string,
    crdr_stopped: crdr_sourcestatus_crdr_stopped,
    crdr_stoppedon: Date,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_sourcestatus_statecode,
    statuscode: crdr_sourcestatus_statuscode,
}>

export type crdr_subscription = TableRow<{
    // Primary Key Column
    readonly crdr_subscriptionid: string,
    crdr_enabled: crdr_subscription_crdr_enabled,
    crdr_eventtype: crdr_subscription_crdr_eventtype,
    crdr_filterminimpact: crdr_subscription_crdr_filterminimpact,
    crdr_filternature: crdr_subscription_crdr_filternature,
    crdr_filterproduct: string,
    crdr_handler: string,
    crdr_name: string,
    crdr_writes: crdr_subscription_crdr_writes,
    readonly createdbyname: string,
    readonly createdbyyominame: string,
    readonly createdonbehalfbyname: string,
    readonly createdonbehalfbyyominame: string,
    readonly modifiedbyname: string,
    readonly modifiedbyyominame: string,
    readonly modifiedonbehalfbyname: string,
    readonly modifiedonbehalfbyyominame: string,
    // Foreign Key Column
    readonly _organizationid_value: `/organization(${string})`,
    readonly organizationidname: string,
    statecode: crdr_subscription_statecode,
    statuscode: crdr_subscription_statuscode,
}>

const enum crdr_assessment_crdr_actionbonus {
"No" = 0,
"Yes" = 1,
}
const enum crdr_assessment_crdr_earlierimpact {
"None" = 169890000,
"Low" = 169890001,
"Medium" = 169890002,
"High" = 169890003,
"Critical" = 169890004,
}
const enum crdr_assessment_crdr_estateimpact {
"None" = 169890000,
"Low" = 169890001,
"Medium" = 169890002,
"High" = 169890003,
"Critical" = 169890004,
}
const enum crdr_assessment_crdr_genericimpact {
"None" = 169890000,
"Low" = 169890001,
"Medium" = 169890002,
"High" = 169890003,
"Critical" = 169890004,
}
const enum crdr_assessment_crdr_nature {
"Breaking" = 169890000,
"Deprecation" = 169890001,
"Behaviour change" = 169890002,
"New capability" = 169890003,
"Licensing" = 169890004,
"Incident" = 169890005,
"Informational" = 169890006,
"Regulatory" = 169890007,
}
const enum crdr_assessment_crdr_overrideimpact {
"None" = 169890000,
"Low" = 169890001,
"Medium" = 169890002,
"High" = 169890003,
"Critical" = 169890004,
}
const enum crdr_assessment_crdr_productionbonus {
"No" = 0,
"Yes" = 1,
}
const enum crdr_assessment_crdr_source {
"Live" = 169890000,
"Fixture" = 169890001,
"Synthetic" = 169890002,
}
const enum crdr_assessment_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_assessment_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_asset_crdr_criticality {
"None" = 169890000,
"Low" = 169890001,
"Medium" = 169890002,
"High" = 169890003,
"Critical" = 169890004,
}
const enum crdr_asset_crdr_environmenttype {
"Production" = 169890000,
"Sandbox" = 169890001,
"Developer" = 169890002,
"Default" = 169890003,
"Trial" = 169890004,
}
const enum crdr_asset_crdr_managed {
"No" = 0,
"Yes" = 1,
}
const enum crdr_asset_crdr_microsoftsystem {
"No" = 0,
"Yes" = 1,
}
const enum crdr_asset_crdr_source {
"Live" = 169890000,
"Fixture" = 169890001,
"Synthetic" = 169890002,
}
const enum crdr_asset_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_asset_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_assetfingerprint_crdr_facet {
"Product" = 169890000,
"Resource type" = 169890001,
"Connector" = 169890002,
"Capability" = 169890003,
"Auth mode" = 169890004,
"Harness" = 169890005,
"Setting" = 169890006,
"Environment type" = 169890007,
"Model" = 169890008,
}
const enum crdr_assetfingerprint_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_assetfingerprint_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_collectionrun_crdr_accesstier {
"Full" = 169890000,
"Reader" = 169890001,
"Maker" = 169890002,
"Public" = 169890003,
}
const enum crdr_collectionrun_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_collectionrun_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_config_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_config_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_decision_crdr_kind {
"Exposure confirmed" = 169890000,
"Exposure dismissed" = 169890001,
"Exposure reopened" = 169890002,
"Rating overridden" = 169890003,
"Override removed" = 169890004,
"Assigned" = 169890005,
}
const enum crdr_decision_crdr_reason {
"Not in use" = 169890000,
"Sandbox only" = 169890001,
"Already handled" = 169890002,
"Owner accepts the risk" = 169890003,
"Rating too high" = 169890004,
"Rating too low" = 169890005,
"Other" = 169890006,
}
const enum crdr_decision_crdr_source {
"Live" = 169890000,
"Fixture" = 169890001,
"Synthetic" = 169890002,
}
const enum crdr_decision_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_decision_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_exposure_crdr_source {
"Live" = 169890000,
"Fixture" = 169890001,
"Synthetic" = 169890002,
}
const enum crdr_exposure_crdr_status {
"New" = 169890000,
"Confirmed" = 169890001,
"Dismissed" = 169890002,
"No longer matches" = 169890003,
"Microsoft system component (not rated)" = 169890004,
}
const enum crdr_exposure_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_exposure_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_feed_crdr_active {
"No" = 0,
"Yes" = 1,
}
const enum crdr_feed_crdr_horizonrule {
"Lifecycle" = 169890000,
"Released" = 169890001,
"Published" = 169890002,
}
const enum crdr_feed_crdr_kind {
"Learn page tables" = 169890000,
"Learn page sections" = 169890001,
"RSS" = 169890002,
"Web page sections" = 169890003,
"PDF change log" = 169890004,
"JSON (API or SPARQL)" = 169890005,
}
const enum crdr_feed_crdr_unrated {
"No" = 0,
"Yes" = 1,
}
const enum crdr_feed_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_feed_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_signal_crdr_actionrequired {
"No" = 0,
"Yes" = 1,
}
const enum crdr_signal_crdr_genericimpact {
"None" = 169890000,
"Low" = 169890001,
"Medium" = 169890002,
"High" = 169890003,
"Critical" = 169890004,
}
const enum crdr_signal_crdr_horizon {
"Now" = 169890000,
"Imminent" = 169890001,
"Future" = 169890002,
}
const enum crdr_signal_crdr_impacttype {
"Risk" = 169890000,
"Opportunity" = 169890001,
"Risk and opportunity" = 169890002,
}
const enum crdr_signal_crdr_nature {
"Breaking" = 169890000,
"Deprecation" = 169890001,
"Behaviour change" = 169890002,
"New capability" = 169890003,
"Licensing" = 169890004,
"Incident" = 169890005,
"Informational" = 169890006,
"Regulatory" = 169890007,
}
const enum crdr_signal_crdr_source {
"Message Center (Graph)" = 169890000,
"Service health (Graph)" = 169890001,
"Roadmap" = 169890002,
"Blog" = 169890003,
"Community archive" = 169890004,
"Manual" = 169890005,
"Feed" = 169890006,
}
const enum crdr_signal_crdr_watched {
"No" = 0,
"Yes" = 1,
}
const enum crdr_signal_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_signal_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_signalfingerprint_crdr_extractedby {
"Rule" = 169890000,
"LLM" = 169890001,
"Manual" = 169890002,
}
const enum crdr_signalfingerprint_crdr_facet {
"Product" = 169890000,
"Resource type" = 169890001,
"Connector" = 169890002,
"Capability" = 169890003,
"Auth mode" = 169890004,
"Harness" = 169890005,
"Setting" = 169890006,
"Environment type" = 169890007,
"Model" = 169890008,
}
const enum crdr_signalfingerprint_crdr_status {
"Accepted" = 169890000,
"Review" = 169890001,
"Rejected" = 169890002,
}
const enum crdr_signalfingerprint_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_signalfingerprint_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_solution_crdr_managed {
"No" = 0,
"Yes" = 1,
}
const enum crdr_solution_crdr_microsoft {
"No" = 0,
"Yes" = 1,
}
const enum crdr_solution_crdr_source {
"Live" = 169890000,
"Fixture" = 169890001,
"Synthetic" = 169890002,
}
const enum crdr_solution_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_solution_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_solutionmember_crdr_source {
"Live" = 169890000,
"Fixture" = 169890001,
"Synthetic" = 169890002,
}
const enum crdr_solutionmember_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_solutionmember_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_sourcestatus_crdr_stopped {
"No" = 0,
"Yes" = 1,
}
const enum crdr_sourcestatus_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_sourcestatus_statuscode {
"Active" = 1,
"Inactive" = 2,
}
const enum crdr_subscription_crdr_enabled {
"No" = 0,
"Yes" = 1,
}
const enum crdr_subscription_crdr_eventtype {
"Signal new" = 169890000,
"Signal changed" = 169890001,
"Incident opened" = 169890002,
"Incident resolved" = 169890003,
"Exposure found" = 169890004,
"Assessment rated" = 169890005,
"Deadline approaching" = 169890006,
"Idea enabled" = 169890007,
"Asset model changed" = 169890008,
"Watch matched" = 169890009,
"Watched item updated" = 169890010,
"Regulatory change" = 169890011,
"Regulatory date" = 169890012,
"Sources stopped" = 169890013,
"Change assigned" = 169890014,
}
const enum crdr_subscription_crdr_filterminimpact {
"None" = 169890000,
"Low" = 169890001,
"Medium" = 169890002,
"High" = 169890003,
"Critical" = 169890004,
}
const enum crdr_subscription_crdr_filternature {
"Breaking" = 169890000,
"Deprecation" = 169890001,
"Behaviour change" = 169890002,
"New capability" = 169890003,
"Licensing" = 169890004,
"Incident" = 169890005,
"Informational" = 169890006,
"Regulatory" = 169890007,
}
const enum crdr_subscription_crdr_writes {
"No" = 0,
"Yes" = 1,
}
const enum crdr_subscription_statecode {
"Active" = 0,
"Inactive" = 1,
}
const enum crdr_subscription_statuscode {
"Active" = 1,
"Inactive" = 2,
}

export interface UxAgentDataApi extends BaseUxAgentDataApi<TableRegistrations, EnumRegistrations> {}

export interface GeneratedComponentProps {
    dataApi: UxAgentDataApi;
}

