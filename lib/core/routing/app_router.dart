import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/routing/route_changes.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../auth/app_role.dart';
import '../auth/access_control.dart';
import '../../presentation/common_widgets/main_layout.dart';
import '../../features/help/presentation/help_assistant.dart';
import '../../presentation/screens/dashboard_screen.dart';
import '../../presentation/screens/artist_head_dashboard_screen.dart';
import '../../presentation/screens/artist_directory_screen.dart';
import '../../presentation/screens/artist_profile_screen.dart';
import '../../presentation/screens/clients_directory_screen.dart';
import '../../presentation/screens/client_profile_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/work_time_report.dart';
import 'package:nizan_crm/features/crm/presentation/screens/client_verification_screen.dart';
import '../../presentation/screens/staff_management_screen.dart';
import '../../presentation/screens/staff_details_screen.dart';
import '../../core/models/employee.dart';
import '../../presentation/screens/slot_management_screen.dart';
import '../../features/slots/presentation/screens/slot_capacity_screen.dart';
import '../../presentation/screens/services_management_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/add_booking_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/manage_booking_screen.dart';
import '../../presentation/screens/add_service_screen.dart';
import 'package:nizan_crm/features/geography/presentation/geography_screen.dart';
import 'package:nizan_crm/features/booking_intel/presentation/booking_intel_screen.dart';
import '../../presentation/screens/addon_services_management_screen.dart';
import '../../presentation/screens/coupons_management_screen.dart';
import '../../presentation/screens/package_detail_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/booking_requests_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_budget_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_invoices_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/administrative_expenses_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/administrative_subscriptions_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/administrative_salaries_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/operations_salaries_screen.dart';
import '../../presentation/screens/hr_salaries_screen.dart';
import '../../features/hr/presentation/screens/attendance_summary_screen.dart';
import '../../features/hr/presentation/screens/hr_evaluation_screen.dart';
import '../../features/hr/leave/presentation/screens/hr_leave_screen.dart';
import '../../features/hr/approvals/presentation/screens/hr_approvals_screen.dart';
import '../../features/hr/home/presentation/screens/hr_home_screen.dart';
import '../../features/hr/designations/presentation/screens/hr_designations_screen.dart';
import '../../features/hr/org/presentation/screens/hr_org_screen.dart';
import '../../features/hr/files/presentation/screens/hr_files_screen.dart';
import '../../features/hr/ess/presentation/screens/hr_logins_screen.dart';
import '../../features/hr/shift/presentation/screens/hr_shift_screen.dart';
import '../../features/hr/timesheet/presentation/screens/hr_timesheet_screen.dart';
import '../../features/hr/regularization/presentation/screens/hr_regularization_screen.dart';
import '../../features/hr/recruitment/presentation/screens/hr_recruitment_screen.dart';
import '../../features/hr/onboarding/presentation/screens/hr_onboarding_screen.dart';
import '../../features/hr/offboarding/presentation/screens/hr_offboarding_screen.dart';
import 'package:nizan_crm/features/hr/assets/presentation/screens/hr_assets_screen.dart';
import 'package:nizan_crm/features/hr/ess/presentation/screens/my_payslips_screen.dart';
import '../../features/hr/reimbursement/presentation/screens/hr_reimbursement_screen.dart';
import '../../features/hr/travel/presentation/screens/hr_travel_screen.dart';
import '../../features/hr/compensation/presentation/screens/hr_compensation_screen.dart';
import '../../features/hr/engagement/presentation/screens/hr_engagement_screen.dart';
import '../../features/hr/letters/presentation/screens/hr_letters_screen.dart';
import '../../features/hr/lms/presentation/screens/hr_lms_screen.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_screen.dart';
import 'package:nizan_crm/features/hr/my_training/presentation/my_training_screen.dart';
import '../../features/hr/grievance/presentation/screens/hr_grievance_screen.dart';
import '../../features/hr/analytics/presentation/screens/hr_analytics_screen.dart';
import '../../features/hr/presentation/screens/attendance_payroll_screen.dart';
import '../../features/hr/policies/presentation/screens/hr_policies_screen.dart';
import '../../features/hr/department_scoring/presentation/screens/hr_department_scoring_screen.dart';
import '../../features/accounts/presentation/screens/sales_returns_screen.dart';
import '../../features/accounts/presentation/screens/hra_screen.dart';


import '../../presentation/screens/login_screen.dart';
import '../../features/sales/presentation/screens/sales_invoices_screen.dart';
import '../../features/sales/presentation/screens/sales_quarterly_screen.dart';
import '../../features/sales/presentation/screens/monthly_bookings_screen.dart';
import '../../features/sales/presentation/screens/cancelled_works_screen.dart';
import '../../features/sales/presentation/screens/booking_map_screen.dart';
import '../../features/marketing/presentation/screens/marketing_dashboard_screen.dart';
import '../../features/marketing/presentation/team/team_dashboard_screen.dart';
import '../../features/marketing/presentation/socials/socials_screen.dart';
import '../../features/marketing/presentation/portfolio/portfolio_screen.dart';
import '../../features/marketing/presentation/creative/creative_director_screen.dart';
import '../../features/portfolio/presentation/portfolio_screen.dart' show ArtistPortfolioScreen;
import '../../features/portfolio/presentation/reels_home_screen.dart' show ReelsHomeScreen;
import '../../features/portfolio/presentation/artist_gallery_screen.dart';
import '../../features/portfolio/presentation/head_reviews_screen.dart';
import '../../features/portfolio/presentation/reel_reviews_screen.dart';
import '../../features/portfolio/presentation/submissions_screen.dart';
import '../../features/portfolio/presentation/ready_to_post_screen.dart';
import '../../features/client_media/presentation/client_media_screen.dart';
import '../../features/portfolio/presentation/review_panel_screen.dart';
import '../../features/marketing/presentation/leadreport/lead_report_screen.dart';
import '../../features/marketing/presentation/campaignhub/campaign_hub_screen.dart';
import '../../features/marketing/presentation/metaleads/meta_screen.dart';
import '../../features/marketing/presentation/markets/markets_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/clients/marketing_clients_screen.dart';
import '../../features/marketing/presentation/coordinations/coordinations_screen.dart';
import '../../features/marketing/presentation/strategies/strategies_screen.dart';
import '../../features/marketing/presentation/weekly/weekly_report_screen.dart';
import '../../features/marketing/presentation/screens/marketing_eod_screen.dart';
import '../../features/marketing/presentation/screens/competitors_screen.dart';
import '../../features/marketing/presentation/screens/growth_scores_screen.dart';
import '../../features/marketing/presentation/screens/content_calendar_screen.dart';
import '../../features/marketing/presentation/screens/content_dashboard_screen.dart';
import '../../features/marketing/presentation/screens/marketing_insights_screen.dart';
import '../../features/marketing/presentation/screens/marketing_analytics_screen.dart';
import '../../features/marketing/presentation/screens/marketing_calendar_screen.dart';
import '../../features/marketing/presentation/screens/marketing_reengagement_screen.dart';
import '../../features/website/presentation/screens/website_home_screen.dart';
import '../../features/website/presentation/screens/section_editor_screen.dart';
import '../../features/website/presentation/screens/website_area_screens.dart';
import '../../presentation/screens/settings_screen.dart';
import '../../presentation/screens/settings/roles_permissions_screen.dart';
import '../../features/org/presentation/screens/departments_screen.dart';
import '../../features/team/presentation/screens/team_management_screen.dart';
import '../../features/sales/presentation/screens/sales_dashboard_screen.dart';
import '../../features/sales/presentation/screens/sales_period_detail_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_vehicles_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_drivers_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_assignments_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fuel_expenses_screen.dart';
import '../../presentation/screens/artist_finance_screen.dart';
import '../../presentation/screens/profile_screen.dart';
import '../../features/trials/presentation/screens/trial_packages_screen.dart';
import '../../presentation/screens/artist_works_screen.dart';
import '../../features/accounts/presentation/screens/accounts_collections_screen.dart';
import '../../features/accounts/presentation/screens/artist_payouts_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/combined_accounts_dashboard_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/cash_transactions_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/operations_dashboard_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/administrative_dashboard_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_fleet_expenses_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/work_profit_screen.dart';
import 'package:nizan_crm/features/associates/presentation/screens/associate_works_screen.dart';
import 'package:nizan_crm/features/associates/presentation/screens/temp_staff_convert_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_reports_screen.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_bills_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_dashboard_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_stock_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_kits_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_alerts_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_expiry_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_reports_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_purchases_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/inventory_vendors_screen.dart';
import 'package:nizan_crm/features/inventory/presentation/screens/artist_inventory_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_workspace_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_person_dashboard_screen.dart';
import 'package:nizan_crm/features/reports/presentation/screens/financial_analyst_report_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/finance_dashboard_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/reports_center_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/sales_report_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/month_end_review_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/monthly_planning_screen.dart';
import 'package:nizan_crm/features/ceo/presentation/screens/ceo_desk_screen.dart';
import 'package:nizan_crm/features/ceo/presentation/screens/ceo_home_screen.dart';
import 'package:nizan_crm/features/ceo/presentation/screens/decision_rules_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/ceo_decisions_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/financial_glossary_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/department_report_screen.dart';
import 'package:nizan_crm/features/finance/services/sales_report_service.dart';
import 'package:nizan_crm/features/finance/presentation/screens/assets_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/bank_balance_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/bank_transactions_screen.dart';
import 'package:nizan_crm/features/reports/presentation/screens/company_reports_screen.dart';
import 'package:nizan_crm/features/reviews/presentation/screens/reviews_screen.dart';
import 'package:nizan_crm/features/client_chat/presentation/client_chat_inbox_page.dart';
import 'package:nizan_crm/features/community/presentation/community_page.dart';
import 'package:nizan_crm/features/mail/presentation/mail_home_page.dart';
import 'package:nizan_crm/features/mail/presentation/mail_thread_view.dart';
import 'package:nizan_crm/features/client_chat/presentation/client_chat_thread_page.dart';
import 'package:nizan_crm/core/utils/report_range.dart' show ReportPreset, ReportRange;
import 'package:nizan_crm/features/allocation/presentation/screens/allocation_board_screen.dart';
import 'package:nizan_crm/features/leave_cover/presentation/cover_screen.dart';
import 'package:nizan_crm/features/allocation/presentation/screens/artist_management_screen.dart';
import 'package:nizan_crm/features/crm/presentation/screens/crm_case_screen.dart';
import 'package:nizan_crm/features/crm/presentation/screens/crm_cases_screen.dart';
import 'package:nizan_crm/features/crm/presentation/screens/crm_my_work_screen.dart';
import 'package:nizan_crm/features/crm/presentation/screens/crm_re_engagement_screen.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_screen.dart';
import 'package:nizan_crm/features/app_clients/presentation/app_clients_inbox_page.dart';
import 'package:nizan_crm/features/app_clients/presentation/app_client_detail_page.dart';
import 'package:nizan_crm/features/it/presentation/screens/it_projects_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/it_project_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/company_projects_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/widgets/project_tabs.dart' show projectTabIndex;
import 'package:nizan_crm/features/it/presentation/screens/it_roadmap_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/it_my_tasks_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/helpdesk_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/monthly_objectives_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/manpower_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/project_budgets_screen.dart';
import 'package:nizan_crm/features/backup/presentation/screens/backup_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/ticket_detail_screen.dart';
import 'package:nizan_crm/features/it/presentation/screens/it_tickets_dashboard_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/depreciation_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/chart_of_accounts_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/journal_voucher_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/trial_balance_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/ledger_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/profit_loss_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/inventory_valuation_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/cash_flow_statement_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/expenses_by_category_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/balance_sheet_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/aging_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/bank_reconciliation_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/gst_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/gstr3b_summary_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/tds_summary_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/tax_filings_screen.dart';
import 'package:nizan_crm/features/finance/presentation/screens/finance_head_dashboard_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/lead_details_screen.dart';
import 'package:nizan_crm/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_dashboard.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/pre_trip_inspection_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/active_job_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_works_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/driver/driver_add_expense_screen.dart';

import 'package:nizan_crm/features/fleet/presentation/screens/fleet_accidents_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_completed_works_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_gps_check_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_km_report_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_day_sheet_screen.dart';
import 'package:nizan_crm/features/fleet/presentation/screens/fleet_service_reminders_screen.dart';
import '../../features/trials/presentation/screens/trials_screen.dart';
import '../../features/trials/presentation/screens/trials_calendar_screen.dart';
import '../../features/trials/presentation/screens/manage_trial_screen.dart';
import '../../features/consultations/presentation/screens/consultations_calendar_screen.dart';
import '../../features/consultations/presentation/screens/consultations_list_screen.dart';
import '../../features/consultations/presentation/screens/consultation_form_screen.dart';
import '../../features/consultations/presentation/screens/consultation_detail_screen.dart';
import '../../features/consultations/presentation/screens/after_call_form_screen.dart';
import '../../features/consultations/presentation/screens/stylist_clients_screen.dart';
import '../../features/consultations/presentation/screens/royal_clients_screen.dart';
import '../../features/consultations/data/stylist_client.dart' show parseDay;
import '../../features/consultations/presentation/screens/stylist_client_screen.dart';
import '../../features/consultations/presentation/screens/stylist_client_form_screen.dart';
import '../../features/consultations/presentation/screens/consultations_dashboard_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_targets_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_goals_report_screen.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_goals_screen.dart';
import 'package:nizan_crm/features/hr/shared/hr_feature_flags.dart';
// Create a global key for the root navigator
final rootNavigatorKey = GlobalKey<NavigatorState>();
final shellNavigatorKey = GlobalKey<NavigatorState>();

DateTime? _parseCalendarFocusDate(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;

  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) return null;

  return DateTime(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
}

/// Maps a concrete route to its sub-feature permission key (`sales.leads`),
/// or null when the route has no finer-grained key (fall back to the module).
String? subKeyForPath(String path) {
  // Sales
  if (path.startsWith('/sales/leads')) return 'sales.leads';
  if (path.startsWith('/sales/dashboard')) return 'sales.dashboard';
  if (path == '/sales/monthly') return 'sales.monthly';
  if (path == '/sales/quarterly') return 'sales.quarterly';
  if (path == '/sales/cancelled') return 'sales.cancelled';
  if (path == '/sales/booking-map') return 'sales.booking_map';
  if (path == '/sales/targets') return 'sales.targets';
  if (path == '/sales/report' || path == '/sales/goals') return 'sales.report';
  if (path == '/sales') return 'sales.invoices';
  // Accounts (payables)
  if (path == '/accounts/dashboard') return 'payables.dashboard';
  if (path == '/accounts/operations-dashboard') return 'payables.dashboard';
  if (path == '/accounts/administrative-dashboard') return 'payables.dashboard';
  if (path == '/accounts/reports') return 'payables.dashboard';
  if (path == '/accounts/invoices') return 'payables.invoices';
  if (path.startsWith('/accounts/bills')) return 'payables.bills';
  if (path == '/accounts/artist-collections') return 'payables.collections';
  if (path == '/accounts/fleet-expenses') return 'payables.fleet_expenses';
  if (path == '/accounts/work-profit') return 'payables.dashboard';
  // Associate Works: whoever works with bookings (the server decides who sees the works and who also sees the fees)
  if (path == '/associate-works' || path == '/associate-works/temp-staff') return 'bookings';
  if (path == '/accounts/admin-expenses') return 'payables.admin_expenses';
  if (path == '/accounts/transactions') return 'payables.transactions';
  if (path == '/accounts/subscriptions') return 'payables.subscriptions';
  if (path == '/accounts/admin-salaries') return 'payables.admin_salaries';
  if (path == '/accounts/operations-salaries') return 'payables.operations_salaries';
  if (path == '/accounts/attendance-payroll') return 'payables.admin_salaries';
  if (path == '/accounts/sales-returns') return 'payables.sales_returns';
  if (path == '/accounts/hra') return 'payables.hra';
  // Company Finance
  if (path == '/company-finance') return 'company_finance.dashboard';
  if (path.startsWith('/company-finance/month-end')) return 'company_finance.month_end';
  if (path.startsWith('/company-finance/planning')) return 'company_finance.month_end';
  if (path.startsWith('/company-finance/decisions')) return 'company_finance.month_end';
  if (path.startsWith('/company-finance/glossary')) return 'company_finance.month_end';
  if (path.startsWith('/company-finance/department')) return 'company_finance.dept_reviews';
  if (path.startsWith('/company-finance/sales')) return 'company_finance.sales_reports';
  if (path.startsWith('/company-finance/reports')) return 'company_finance.reports';
  if (path.startsWith('/company-finance/bank-balance')) return 'company_finance.bank_balance';
  if (path.startsWith('/company-finance/assets')) return 'company_finance.assets';
  if (path.startsWith('/company-finance/depreciation')) return 'company_finance.depreciation';
  if (path.startsWith('/company-finance/chart')) return 'company_finance.chart';
  if (path.startsWith('/company-finance/journal')) return 'company_finance.journal';
  if (path.startsWith('/company-finance/trial-balance')) return 'company_finance.trial_balance';
  // Inventory Valuation is a Business Overview report — reuse P&L access so it's
  // visible to the same finance audience without a new permission key.
  if (path.startsWith('/company-finance/inventory-valuation')) return 'company_finance.pnl';
  // Cash Flow is a Business Overview report — reuse P&L access.
  if (path.startsWith('/company-finance/cash-flow')) return 'company_finance.pnl';
  if (path.startsWith('/company-finance/expenses-by-category')) return 'company_finance.pnl';
  if (path.startsWith('/company-finance/ledger')) return 'company_finance.ledger';
  if (path.startsWith('/company-finance/profit-loss')) return 'company_finance.pnl';
  if (path.startsWith('/company-finance/balance-sheet')) return 'company_finance.balance_sheet';
  if (path.startsWith('/company-finance/aging')) return 'company_finance.aging';
  if (path.startsWith('/company-finance/reconciliation')) return 'company_finance.reconciliation';
  if (path.startsWith('/company-finance/gstr3b')) return 'company_finance.gst';
  if (path.startsWith('/company-finance/tds')) return 'company_finance.gst';
  if (path.startsWith('/company-finance/tax-filings')) return 'company_finance.gst';
  if (path.startsWith('/company-finance/gst')) return 'company_finance.gst';
  // Inventory
  if (path == '/inventory') return 'inventory.dashboard';
  if (path.startsWith('/inventory/stock')) return 'inventory.stock';
  if (path.startsWith('/inventory/kits')) return 'inventory.kits';
  if (path.startsWith('/inventory/alerts')) return 'inventory.alerts';
  if (path.startsWith('/inventory/expiry')) return 'inventory.expiry';
  if (path.startsWith('/inventory/reports')) return 'inventory.reports';
  if (path.startsWith('/inventory/purchases')) return 'inventory.purchases';
  if (path.startsWith('/inventory/vendors')) return 'inventory.vendors';
  // Fleet
  if (path.startsWith('/fleet/assignments')) return 'fleet.assignments';
  if (path.startsWith('/fleet/vehicles')) return 'fleet.vehicles';
  if (path.startsWith('/fleet/drivers')) return 'fleet.drivers';
  if (path.startsWith('/fleet/fuel')) return 'fleet.fuel';
  if (path.startsWith('/fleet/accidents')) return 'fleet.accidents';
  if (path.startsWith('/fleet/completed-works')) return 'fleet.completed';
  if (path.startsWith('/fleet/km-report')) return 'fleet.km_report';
  // The day sheet is the per-day drill-down of the km report, so it shares its permission.
  if (path.startsWith('/fleet/day-sheet')) return 'fleet.km_report';
  // The GPS check is the km report checked against the tracker, so it shares its permission.
  if (path.startsWith('/fleet/gps-check')) return 'fleet.km_report';
  if (path.startsWith('/fleet/service-reminders')) return 'fleet.reminders';
  // Marketing
  if (path.startsWith('/marketing/competitors')) return 'marketing.competitors';
  if (path.startsWith('/marketing/scores')) return 'marketing.scores';
  if (path.startsWith('/marketing/insights')) return 'marketing.insights';
  if (path.startsWith('/marketing/re-engagement')) return 'marketing.insights';
  // Clients & Reviews is the client list with their review answers (contact masked unless agreed), the same people re-engagement reads.
  if (path.startsWith('/marketing/clients')) return 'marketing.insights';
  if (path.startsWith('/marketing/analytics')) return 'marketing.analytics';
  if (path.startsWith('/marketing/calendar')) return 'marketing.calendar';
  if (path.startsWith('/marketing/leads-report')) return 'marketing.leads_report';
  if (path.startsWith('/marketing/campaigns')) return 'marketing.campaigns';
  // Meta (ad spend sync + Lead Ads, /marketing/meta and /marketing/meta-leads) feeds the Campaigns hub, so it shares its permission.
  if (path.startsWith('/marketing/meta')) return 'marketing.campaigns';
  // Countries & Cities is the market list campaigns are aimed at, so it shares the Campaigns permission.
  if (path.startsWith('/marketing/markets')) return 'marketing.campaigns';
  if (path.startsWith('/marketing/team')) return 'marketing.eod'; // the Team Dashboard is the EOD tracker's successor: same people, same key
  if (path.startsWith('/marketing/dashboard')) return 'marketing.dashboard';
  // Staff / HR
  if (path == '/hr/salaries') return 'staff.salaries';
  if (path == '/hr/slot-capacity') return 'staff.slots';
  if (path == '/hr/slots') return 'staff.slots';
  if (path == '/hr/attendance') return 'staff.attendance';
  if (path == '/hr/evaluation') return 'staff.evaluation';
  if (path == '/hr/leave') return 'leave';
  if (path == '/hr/approvals') return 'approvals';
  if (path == '/hr/designations') return 'designations';
  if (path == '/hr/org') return 'org';
  if (path == '/hr/files') return 'hr_files';
  if (path == '/hr/shift') return 'shift';
  if (path == '/hr/timesheet') return 'timesheet';
  if (path == '/hr/regularization') return 'regularization';
  if (path == '/hr/recruitment') return 'recruitment';
  if (path == '/hr/onboarding') return 'onboarding';
  if (path == '/hr/offboarding') return 'offboarding';
  if (path == '/hr/assets') return 'offboarding';
  if (path == '/hr/reimbursements') return 'reimbursement';
  if (path == '/hr/travel') return 'travel';
  if (path == '/hr/compensation') return 'compensation';
  if (path == '/hr/engagement') return 'engagement';
  if (path == '/hr/letters') return 'hr_letters';
  if (path == '/hr/lms') return 'lms';
  if (path == '/hr/grievance') return 'grievance';
  if (path == '/hr/analytics') return 'hr_analytics';
  if (path == '/hr/policies') return 'hr_policies';
  if (path == '/hr/department-scoring') return 'staff.evaluation';
  if (path.startsWith('/staff')) return 'staff.employees';
  return null;
}

/// The only screens the CEO login opens. The permission matrix is too generous for this role: one sub-key such as
/// `staff.evaluation` makes its WHOLE module look visible, which would open HR files and compensation. (The server refuses the
/// pay and bank data anyway — backend utils/ceoAccess.js; this keeps the screens from opening at all.)
const _ceoScreens = [
  '/ceo',
  '/projects',
  '/monthly-objectives',
  '/accounts/dashboard',
  '/accounts/work-profit',
  '/associate-works',
  '/company-finance/month-end',
  '/company-finance/decisions',
  '/company-finance/planning',
  '/company-finance/department',
  '/company-finance/sales/summary',
  '/company-finance/sales/by-package',
  '/company-finance/sales/by-salesperson',
  '/company-finance/sales/by-customer',
  '/company-finance/profit-loss',
  '/company-finance/aging',
  '/company-finance/reports',
  '/company-finance/tax-filings',
  '/marketing/insights',
  '/marketing/creative', // the Creative Director dashboard (read-only for leadership)
  '/artist-gallery', // every artist's finished work — to watch, not to add to (the user, 2026-12-04: "CEO needs show the portfolio")
  '/review-panel', // the reel review panel's results, to read (who reviews is the Creative Director's)
  '/hr/analytics',
  '/hr/evaluation',
  '/hr/department-scoring',
  '/reports',
  // (no Client reviews and no CRM screens: the user took both out of the leadership login, 2026-12-04)
  '/booking/allocation',
  '/booking/cover',
  '/artist-management',
  '/notifications',
  '/mail',
  '/community',
  '/profile',
];

// The leadership login is read-only: the one-time temporary-staff conversion under Associate Works rewrites bookings, so it is not theirs.
bool _ceoMayOpen(String path) => path != '/associate-works/temp-staff' && _ceoScreens.any((p) => path == p || path.startsWith('$p/'));

bool isRouteAllowed(String path, Access access,
    {bool inventoryAccess = false, bool inventoryManage = false}) {
  final role = access.role;
  if (path == '/' || path == '/auth/loading') return access.canSeeDashboard;
  // For the CEO / Executive Director the allow-list above is the WHOLE rule. Their role's permission list is not consulted: an admin
  // can trim it, an older login may carry only part of it, and a leader must never be bounced silently to the home screen from a
  // menu item that is offered to them. (What they may read is decided by the server: it refuses every pay and bank route and every
  // change — backend utils/ceoAccess.js.)
  // Mock preview screens stay hidden for everyone, the CEO included.
  if (!kShowHrPreviewScreens && (path == '/hr/department-scoring' || path == '/hr/policies')) return false;
  // Internal staff mail: every signed-in login (the server shows each person only their own mailbox).
  if (path == '/mail' || path.startsWith('/mail/')) return true;
  // Community groups: every signed-in login (the server shows each person only the groups they are in).
  if (path == '/community' || path.startsWith('/community/')) return true;
  // Reels to review: anyone the Creative Director puts on the review panel, of any department — open to every login (the server gives
  // each only the reels given to them), so the notice's link works before the menu knows they are on the panel
  if (path == '/reel-reviews') return true;
  // …plus the Calendar when their role has been given it (read-only there: no new booking, no edit — calendar_screen.dart).
  if (access.isCeo) return _ceoMayOpen(path) || (path.startsWith('/calendar') && access.canSeeCalendar);
  // the head's reviews: the Artist Head, and also the Creative Director and management (before the Artist Head's own rule)
  if (path == '/artist-head/reviews') return access.canReviewArtists;
  // the Artist Gallery: Marketing, the Creative Director, the Artist Head, management (only the CD and admin / management add to it)
  if (path == '/artist-gallery') return access.canSeeArtistGallery;
  // the review panel: who reviews (the Creative Director), sending (and the Artist Head), the results
  if (path == '/review-panel') return access.canSeePanelResults;
  if (path.startsWith('/artist-head')) {
    return access.canSeeArtistHead;
  }
  // every artist's work times from the day-of flow: admin / manager / the Artist Head
  if (path == '/work-time') return access.canSeeWorkTimeReport;
  // the videos artists sent the Creative Director (approve / send back): the CD and admin / management (before the artists' own rule)
  if (path == '/portfolio-submissions') return access.canManageArtistGallery;
  // the approved videos Marketing posts on Instagram (posted with its link / not posting): Marketing, the CD, admin / management
  if (path == '/ready-to-post') return access.canPostArtistWork;
  // the brides' own photos / videos (the server decides who: Marketing, the CD, the booking team, management)
  if (path == '/client-media') return access.canSeeCreativeWork || access.canSeeBookings || access.isCeo;
  // the artists' portfolio — only the artists (and assistants) themselves
  if (path.startsWith('/portfolio')) return access.canSeePortfolio;
  // Reels — the artist's first screen (every artist's videos, the last uploaded first)
  if (path == '/reels') return access.canSeePortfolio;
  if (path.startsWith('/ceo')) return access.canSeeCeoHome;
  // The CRM team's work: the dashboard, a member's figures and the month-end review are the CRM Head's (and management's); a member's
  // own work, the cases and the call list are the whole team's. (The server decides what each sees inside — backend crmController.js.)
  // the weekly form and the registers of the CRM report are the whole team's to fill in (the head approves)
  if (path == '/crm/dashboard' || path.startsWith('/crm/team') || path == '/crm/month-end') return access.canSeeCrmDashboard;
  if (path.startsWith('/crm')) return access.canSeeCrmWork;
  // the smart booking allocation — before the generic '/booking' rule below
  if (path.startsWith('/booking/allocation') || path == '/artist-management') return access.canSeeAllocation;
  if (path == '/booking/cover') return access.canSeeAllocation;
  // Client Chat and App Clients before the general /client rule (it would match /client-chat too): hidden while the client app is not
  // live (kClientAppLive), else the client-facing staff of Client Reviews
  if (path.startsWith('/client-chat')) return access.canSeeClientChat;
  if (path.startsWith('/app-clients')) return access.canSeeAppClients;
  if (path.startsWith('/client')) return access.canSeeClients;
  if (path.startsWith('/calendar')) return access.canSeeCalendar;
  if (path.startsWith('/booking/manage')) {
    return access.canSeeBookings || access.canSeeCalendar || role == AppRole.fleetManager;
  }
  if (path.startsWith('/booking/add')) {
    // Marketing's shoot planners book the makeup for a shoot ("Book the work" on a shoot plan) — the form then makes only a
    // marketing-shoot work (AddBookingScreen)
    return access.canSeeBookings || access.canSeeSales || access.canSeeCreativeWork;
  }
  if (path.startsWith('/booking')) return access.canSeeBookings;
  if (path.startsWith('/services')) return access.canSeeServices;
  if (path == '/hr/slots') return access.canSeeSub('staff.slots');
  // Same keys as the HRMS menu items (and subKeyForPath above).
  if (path == '/hr/slot-capacity') return access.canSeeSub('staff.slots');
  if (path == '/hr/salaries') return access.canSeeSub('staff.salaries');
  if (path == '/hr/attendance') return access.canSeeSub('staff.attendance');
  if (path == '/hr/evaluation') return access.canSeeSub('staff.evaluation');
  // Leave is open to every signed-in user. The server decides what they see:
  // admin + HR department get the leave desk (everyone's requests), everyone
  // else only their own leave. Gating it on the `leave` permission locked HR
  // logins out of Leave Management even though the HRMS menu showed it.
  if (path == '/hr/leave') return true;
  // Own payslips — every signed-in staff member (server returns only theirs).
  if (path == '/hr/my-payslips') return true;
  // Own trainings (2026-12-08) — every signed-in staff member (server returns only theirs).
  if (path == '/hr/my-training') return true;
  if (path == '/hr/approvals') {
    return access.isFullAccess || access.isDepartmentHead || access.isHrRole || access.has('approvals', false);
  }
  // HR Home (ESS landing) — anyone with an employee self-service footing.
  // Self-service screens (owner 2026-11-26: every staff member, in every view).
  // The server returns only the caller's own records; HR / heads get more.
  if (path == '/hr/home') return true;
  if (path == '/hr/designations') {
    return access.isFullAccess ||
        access.canSeeStaff ||
        access.has('designations', false) ||
        access.has('settings', false);
  }
  if (path == '/hr/org') {
    return access.canSeeStaff || access.isDepartmentHead || access.has('org', false);
  }
  // Files: HR manages everyone's; an ESS employee sees their own.
  if (path == '/hr/files') return true;
  // Issuing logins is HR's job (not department heads — it lists every employee).
  if (path == '/hr/logins') return access.isFullAccess || access.isHrRole;
  // Shift management — HR/managers.
  if (path == '/hr/shift') {
    return access.canSeeStaff || access.isDepartmentHead || access.has('shift', false);
  }
  // Time tracker — every employee (ESS) files their own; HR/managers review.
  if (path == '/hr/timesheet') return true;
  // Attendance regularization — ESS + HR/managers.
  if (path == '/hr/regularization') return true;
  // Recruitment / onboarding / offboarding — HR/managers only.
  if (path == '/hr/recruitment') {
    return access.canSeeStaff || access.isDepartmentHead || access.has('recruitment', false);
  }
  // Onboarding, assets, exits and letters are HR's work (not department heads).
  if (path == '/hr/onboarding') {
    return access.canSeeStaff || access.has('onboarding', false) || access.has('recruitment', false);
  }
  // Employee assets — HR, and dept heads for their own team (server-scoped).
  if (path == '/hr/assets') {
    return access.canSeeStaff || access.has('offboarding', false);
  }
  if (path == '/hr/offboarding') {
    return access.canSeeStaff || access.has('offboarding', false);
  }
  // Reimbursements & travel — ESS files their own; HR/managers review.
  if (path == '/hr/reimbursements') return true;
  if (path == '/hr/travel') return true;
  // Compensation — HR/managers only.
  if (path == '/hr/compensation') {
    return access.canSeeStaff || access.isDepartmentHead || access.has('compensation', false);
  }
  // Engagement feed + Learning — everyone (ESS) reads/enrols.
  if (path == '/hr/engagement') {
    return true;
  }
  if (path == '/hr/lms') {
    return true;
  }
  // Artist Training — HR, the Artist Head and department heads (the server scopes a head to their own people)
  if (path == '/hr/artist-training') return canSeeArtistTraining(access);
  // Grievance — ESS raises; HR works the queue.
  if (path == '/hr/grievance') {
    return true;
  }
  // HR Letters + Analytics — HR/managers only.
  if (path == '/hr/letters') {
    return access.canSeeStaff || access.has('hr_letters', false);
  }
  if (path == '/hr/analytics') {
    return access.canSeeStaff || access.isDepartmentHead || access.has('hr_analytics', false);
  }
  // Company & HR Policies — accessible to all employees & staff (essential handbook & code of conduct).
  if (path == '/hr/policies') {
    if (!kShowHrPreviewScreens) return false; // mock screen — hidden for now
    return access.canSeeStaff || access.isDepartmentHead || access.has('leave', false) || access.canSeeDashboard;
  }
  // Department & Employee Scoring — evaluation & staff performance.
  if (path == '/hr/department-scoring') {
    if (!kShowHrPreviewScreens) return false; // mock screen — hidden for now
    return access.canSeeStaff || access.isDepartmentHead || access.canSeeSub('staff.evaluation');
  }
  if (path.startsWith('/staff')) return access.canSeeSub('staff.employees');
  if (path.startsWith('/sales')) {
    final sub = subKeyForPath(path);
    return sub != null ? access.canSeeSub(sub) : access.canSeeSales;
  }
  if (path.startsWith('/company-reports')) {
    return access.canSeeCompanyReports;
  }
  // Client reviews — CRM/sales/accounts + full access (admin/manager).
  if (path.startsWith('/reviews')) {
    return access.canSeeClientReviews;
  }
  // Client concierge chat — same client-facing staff as reviews.
  if (path.startsWith('/client-chat')) {
    return access.canSeeClientChat;
  }
  // Bridal app clients (brides) — same client-facing staff.
  if (path.startsWith('/app-clients')) {
    return access.canSeeAppClients;
  }
  if (path == '/it/my-tasks' || path == '/my-tasks') {
    return access.canSeePlanning || access.canSeeIt;
  }
  if (path.startsWith('/it/')) return access.canSeeIt;
  if (path.startsWith('/projects') || path == '/my-tasks') return access.canSeePlanning; // company-wide projects (department-scoped server-side)
  if (path.startsWith('/helpdesk')) return true; // every department can raise/track tickets
  // Every team member opens their own month; the server shows each person only their department's objectives and what is assigned to them.
  if (path == '/monthly-objectives' || path.startsWith('/monthly-objectives/')) return true;
  // Finance's list of project costs waiting for approval: the server says who may open it (Finance) and who may decide (the finance head).
  if (path == '/project-budgets') return true;
  // Projects asking HR for people: HR sees every request, a department head the ones to answer, and whoever asked their own —
  // the server scopes the list, so the screen is open to everyone signed in (notifications link here).
  if (path == '/manpower') return true;
  if (path.startsWith('/backup')) return true; // screen self-scopes; backend enforces per-target access
  // Checked before '/finance', which it would otherwise match as a prefix.
  if (path.startsWith('/finance-head')) return access.canSeeFinanceHeadDashboard;
  if (path.startsWith('/company-finance')) {
    final sub = subKeyForPath(path);
    return sub != null ? access.canSeeSub(sub) : access.canSeeCompanyFinance;
  }
  if (path.startsWith('/finance')) return access.canSeeFinance;
  // Artist "My Inventory" needs the inventoryAccess flag; the manager views
  // need the inventory-manager (or full-access) role. Artists with inventory
  // access reach their own inventory + their own kit. A dual-role artist
  // (inventoryManage) may reach every inventory route regardless of the active
  // workspace, so switching between workspaces never trips the guard.
  if (path == '/inventory/my') {
    return access.canManageInventory ||
        inventoryManage ||
        (role == AppRole.artist && inventoryAccess);
  }
  if (path == '/inventory/kits') {
    return access.canSeeSub('inventory.kits') ||
        inventoryManage ||
        (role == AppRole.artist && inventoryAccess);
  }
  if (path.startsWith('/inventory')) {
    final sub = subKeyForPath(path);
    if (inventoryManage) return true;
    return sub != null ? access.canSeeSub(sub) : access.canManageInventory;
  }
  // Department heads may open Administrative Expenses to submit their own
  // department's expenses (Accounts approves the payment).
  if (path == '/accounts/admin-expenses') return access.canSeeAdminExpenses;
  if (path.startsWith('/accounts')) {
    final sub = subKeyForPath(path);
    return sub != null ? access.canSeeSub(sub) : access.canSeePayables;
  }
  if (path.startsWith('/fleet')) {
    final sub = subKeyForPath(path);
    return sub != null ? access.canSeeSub(sub) : access.canSeeFleet;
  }
  // Team N Website — admin + marketing_admin (or a website.* grant); tabs gate themselves.
  if (path.startsWith('/website')) return access.canSeeWebsite;
  // the Creative Director dashboard, and the creative screens it works in — open to the Creative Director (User.creativeDirector) as
  // well as Marketing; everything else under /marketing keeps the Marketing rules below
  if (path.startsWith('/marketing/creative')) return access.canSeeCreativeDirector;
  if (path.startsWith('/marketing/portfolio') || path.startsWith('/marketing/socials') || path.startsWith('/marketing/content')) return access.canSeeCreativeWork;
  if (path.startsWith('/marketing/team') || path.startsWith('/marketing/eod')) return access.canSeeMarketingTeam;
  if (path.startsWith('/marketing')) {
    final sub = subKeyForPath(path);
    return sub != null ? access.canSeeSub(sub) : access.canManageMarketing;
  }
  // Gate on the dedicated Trials permission (matches the sidebar's
  // access.canSeeTrials). Using canSeeBookings here meant a role granted
  // "Trials" but not "Bookings" (e.g. HR) saw the menu item yet got bounced on
  // open. canSeeTrials falls back to canSeeBookings for permission-less legacy
  // roles, so nothing changes for them.
  if (path.startsWith('/trials')) return access.canSeeTrials;
  if (path.startsWith('/consultations')) return access.canSeeConsultations;
  if (path.startsWith('/stylist')) return access.canSeeConsultations;
  if (path.startsWith('/driver')) return role == AppRole.driver || role == AppRole.fleetManager || access.isFullAccess;
  if (path.startsWith('/reports')) return access.canSeeCEOReport;
  if (path.startsWith('/settings')) return access.canSeeSettings;
  if (path.startsWith('/team')) return access.canManageTeam;
  return true; // unknown routes — let the 404 handle it
}

/// A route the signed-in user is guaranteed to be able to open.
///
/// Prefers their configured landing page, but ONLY when they can actually
/// access it. A custom role (e.g. "Sales Manager") resolves to
/// [AppRole.unknown], whose default home is '/', and its landing page may be
/// left as '/' too — yet it might not have the `dashboard` permission. Without
/// this check the guard would redirect '/' → '/', which go_router treats as a
/// no-op, so the dashboard would render despite being unticked. Here we fall
/// back to the first section the role can actually reach.
///
/// [skipReels]: the first page that is NOT Reels — where Reels sends an artist when it has nothing to play.
String landingRouteFor(Access access,
    {bool inventoryAccess = false, bool inventoryManage = false, bool skipReels = false}) {
  // The CRM Head lands on the CRM dashboard. (Their role's home on the server stays /booking/requests, which an older build knows.)
  if (access.isCrmHead) return '/crm/dashboard';
  // The CEO / Executive Director always land on Home (the Dashboard | Sales tabs) — never on another screen their role was given,
  // such as the Calendar, which comes earlier in the list below (the user, 2026-12-04).
  if (access.isCeo) return '/ceo';
  // An artist (an assistant, the Creative Director — the artist role) opens on Reels: every artist's videos full screen, the last
  // uploaded first; its ☰ opens the whole app (the user, 2026-12-09). With nothing to play it goes on to Home (reels_home_screen.dart).
  if (access.canSeePortfolio && !skipReels) return '/reels';
  final configured = access.homeRoute;
  if (configured.isNotEmpty &&
      !(skipReels && configured == '/reels') &&
      isRouteAllowed(configured, access,
          inventoryAccess: inventoryAccess, inventoryManage: inventoryManage)) {
    return configured;
  }
  // Fall back to the first route the role can actually open. Each module lists
  // its sub-routes so a role with only, say, `sales.leads` still lands on a page
  // it can reach (not the module's default sub-page it may lack).
  const candidates = <String>[
    '/',
    '/sales/dashboard', '/sales/leads', '/sales', '/sales/monthly', '/sales/quarterly', '/sales/cancelled',
    '/booking/requests',
    '/clients',
    '/calendar',
    '/finance',
    '/company-reports',
    '/company-finance', '/company-finance/assets',
    '/ceo',
    '/accounts/dashboard', '/accounts/invoices', '/accounts/bills',
    '/accounts/artist-collections', '/accounts/fleet-expenses', '/accounts/work-profit',
    '/accounts/admin-expenses', '/accounts/transactions', '/accounts/subscriptions',
    '/accounts/admin-salaries', '/accounts/operations-salaries',
    '/accounts/attendance-payroll', '/accounts/sales-returns', '/accounts/hra',
    '/marketing/dashboard', '/marketing/competitors', '/marketing/scores',
    '/marketing/content/dashboard', '/marketing/content/calendar',
    '/website',
    '/inventory', '/inventory/stock', '/inventory/kits', '/inventory/alerts',
    '/inventory/expiry', '/inventory/reports', '/inventory/purchases', '/inventory/vendors',
    '/fleet/assignments', '/fleet/vehicles', '/fleet/drivers', '/fleet/fuel',
    '/fleet/accidents', '/fleet/completed-works', '/fleet/service-reminders',
    '/fleet/km-report',
    '/staff', '/hr/slots', '/hr/slot-capacity', '/hr/salaries', '/hr/evaluation',
    '/hr/home', '/hr/leave', '/hr/approvals', '/hr/designations', '/hr/org',
    '/hr/files', '/hr/logins', '/hr/shift', '/hr/timesheet', '/hr/regularization',
    '/hr/recruitment', '/hr/onboarding', '/hr/offboarding', '/hr/assets',
    '/hr/reimbursements', '/hr/travel', '/hr/compensation',
    '/hr/engagement', '/hr/lms', '/hr/grievance', '/hr/letters', '/hr/analytics',
  ];
  for (final route in candidates) {
    if (isRouteAllowed(route, access,
        inventoryAccess: inventoryAccess, inventoryManage: inventoryManage)) {
      return route;
    }
  }
  return '/login';
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.read(authControllerProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    // dialogs and the video player open on the root navigator: autoplaying previews watch it to stop when covered
    observers: [ref.read(rootRouteWatchProvider)],
    refreshListenable: auth,
    initialLocation: '/',
    // An unknown location (e.g. a stale build after a route was added, or a
    // home route the current build doesn't know) must never strand the user on
    // a "Page Not Found". Send them to a page their role can actually open.
    onException: (context, state, router) {
      if (!auth.isAuthenticated) {
        router.go('/login');
        return;
      }
      final access = Access.of(auth.session);
      final inventoryAccess = auth.session?.inventoryAccess ?? false;
      final inventoryManage = auth.session?.inventoryManage ?? false;
      router.go(landingRouteFor(access,
          inventoryAccess: inventoryAccess, inventoryManage: inventoryManage));
    },
    redirect: (context, state) {
      final path = state.uri.path;
      final isLoadingRoute = path == '/auth/loading';
      final isLoginRoute = path == '/login';

      // The page the user was on before being sent to loading/login, so a
      // browser refresh (or a session restore) returns them to it instead of
      // the role's landing page.
      String? returnTo;
      if (isLoadingRoute || isLoginRoute) {
        returnTo = state.uri.queryParameters['from'];
      } else if (path != '/') {
        returnTo = state.uri.toString();
      }
      String withFrom(String target) => returnTo == null
          ? target
          : '$target?from=${Uri.encodeComponent(returnTo)}';

      if (auth.isInitializing) {
        return isLoadingRoute ? null : withFrom('/auth/loading');
      }

      if (!auth.isAuthenticated) {
        return isLoginRoute ? null : withFrom('/login');
      }

      final access = Access.of(auth.session);
      final inventoryAccess = auth.session?.inventoryAccess ?? false;
      final inventoryManage = auth.session?.inventoryManage ?? false;

      // After login / session restore: go back to the page the user was on if
      // their role may open it; otherwise land on a page the role can open
      // (respecting its configured home when accessible).
      if (isLoadingRoute || isLoginRoute) {
        final back = returnTo == null ? null : Uri.tryParse(returnTo);
        if (back != null &&
            back.path.startsWith('/') &&
            back.path != '/auth/loading' &&
            back.path != '/login' &&
            isRouteAllowed(back.path, access,
                inventoryAccess: inventoryAccess,
                inventoryManage: inventoryManage)) {
          return returnTo;
        }
        return landingRouteFor(access,
            inventoryAccess: inventoryAccess, inventoryManage: inventoryManage);
      }

      // Role-based route guards.
      if (!isRouteAllowed(path, access,
          inventoryAccess: inventoryAccess, inventoryManage: inventoryManage)) {
        return landingRouteFor(access,
            inventoryAccess: inventoryAccess, inventoryManage: inventoryManage);
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/auth/loading',
        builder: (context, state) => const _AuthLoadingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) {
          // Provide appropriate title based on route
          String title = 'Team N ERP';
          if (state.uri.path == '/') {
            title = 'Dashboard Overview';
          } else if (state.uri.path == '/clients') {
            title = 'Clients Directory';
          } else if (state.uri.path == '/booking/requests') {
            title = 'Booking Requests';
          } else if (state.uri.path == '/calendar') {
            title = 'Calendar Scheduler';
          } else if (state.uri.path == '/services') {
            title = 'Services Management';
          } else if (state.uri.path == '/services/regions') {
            title = 'Geography';
          } else if (state.uri.path == '/booking-intel') {
            title = 'Booking Intelligence';
          } else if (state.uri.path == '/services/addons') {
            title = 'Add-on Services';
          } else if (state.uri.path == '/services/coupons') {
            title = 'Coupons';
          } else if (state.uri.path == '/staff') {
            title = 'Staff Management';
          } else if (state.uri.path == '/hr/slots') {
            title = 'Slot Management';
          } else if (state.uri.path == '/hr/evaluation') {
            title = '5-Pillar Evaluations';
          } else if (state.uri.path == '/hr/leave') {
            title = 'Leave';
          } else if (state.uri.path == '/mail' || state.uri.path.startsWith('/mail/')) {
            title = 'N Mail';
          } else if (state.uri.path == '/community' || state.uri.path.startsWith('/community/')) {
            title = 'Community';
          } else if (state.uri.path == '/hr/approvals') {
            title = 'Approvals';
          } else if (state.uri.path == '/hr/home') {
            title = 'HR Home';
          } else if (state.uri.path == '/hr/designations') {
            title = 'Designations';
          } else if (state.uri.path == '/hr/org') {
            title = 'Organization';
          } else if (state.uri.path == '/hr/files') {
            title = 'Files';
          } else if (state.uri.path == '/hr/logins') {
            title = 'Employee Logins';
          } else if (state.uri.path == '/hr/shift') {
            title = 'Shifts & Roster';
          } else if (state.uri.path == '/hr/timesheet') {
            title = 'Time Tracker';
          } else if (state.uri.path == '/hr/regularization') {
            title = 'Regularization';
          } else if (state.uri.path == '/hr/recruitment') {
            title = 'Recruitment';
          } else if (state.uri.path == '/hr/onboarding') {
            title = 'Onboarding';
          } else if (state.uri.path == '/hr/my-payslips') {
            title = 'My Payslips';
          } else if (state.uri.path == '/hr/my-training') {
            title = 'My Training';
          } else if (state.uri.path == '/hr/assets') {
            title = 'Employee Assets';
          } else if (state.uri.path == '/hr/offboarding') {
            title = 'Offboarding';
          } else if (state.uri.path == '/hr/reimbursements') {
            title = 'Reimbursements';
          } else if (state.uri.path == '/hr/travel') {
            title = 'Travel';
          } else if (state.uri.path == '/hr/compensation') {
            title = 'Compensation';
          } else if (state.uri.path == '/hr/engagement') {
            title = 'Engagement';
          } else if (state.uri.path == '/hr/lms') {
            title = 'Orientation & Training';
          } else if (state.uri.path == '/hr/artist-training') {
            title = 'Artist Training';
          } else if (state.uri.path == '/hr/grievance') {
            title = 'Grievances';
          } else if (state.uri.path == '/hr/letters') {
            title = 'HR Letters';
          } else if (state.uri.path == '/hr/analytics') {
            title = 'HR Analytics';
          } else if (state.uri.path == '/sales') {
            title = 'Sales & Invoices';
          } else if (state.uri.path == '/sales/dashboard') {
            title = 'Sales Dashboard';
          } else if (state.uri.path == '/sales/dashboard/today') {
            title = "Today's Sales";
          } else if (state.uri.path == '/sales/dashboard/week') {
            title = 'This Week';
          } else if (state.uri.path == '/sales/dashboard/day') {
            title = 'Day Report';
          } else if (state.uri.path == '/sales/monthly') {
            title = 'Monthly Bookings';
          } else if (state.uri.path == '/sales/quarterly') {
            title = 'Quarterly Performance';
          } else if (state.uri.path == '/sales/cancelled') {
            title = 'Cancelled Works';
          } else if (state.uri.path == '/sales/booking-map') {
            title = 'Booking Map';
          } else if (state.uri.path == '/sales/targets') {
            title = 'Sales Targets';
          } else if (state.uri.path == '/sales/report') {
            title = 'Sales Report & Goals';
          } else if (state.uri.path == '/sales/goals') {
            title = 'Goals';
          } else if (state.uri.path == '/sales/calendar') {
            title = 'Sales Calendar';
          } else if (state.uri.path == '/reports/analyst') {
            title = 'Financial Report';
          } else if (state.uri.path == '/company-reports') {
            title = 'Company Reports';
          } else if (state.uri.path == '/projects') {
            title = 'Company Projects';
          } else if (state.uri.path == '/monthly-objectives') {
            title = 'Monthly Objectives';
          } else if (state.uri.path == '/project-budgets') {
            title = 'Project budgets';
          } else if (state.uri.path == '/manpower') {
            title = 'Manpower';
          } else if (state.uri.path == '/company-finance') {
            title = 'Finance Dashboard';
          } else if (state.uri.path == '/company-finance/month-end') {
            title = 'Month-End Review';
          } else if (state.uri.path == '/company-finance/planning') {
            title = 'Monthly Planning';
          } else if (state.uri.path == '/ceo') {
            title = 'Home';
          } else if (state.uri.path == '/ceo/decisions') {
            title = 'Decisions';
          } else if (state.uri.path == '/ceo/rules') {
            title = 'Decision rules';
          } else if (state.uri.path == '/company-finance/decisions') {
            title = 'CEO Decisions';
          } else if (state.uri.path == '/company-finance/glossary') {
            title = 'Financial Glossary';
          } else if (state.uri.path.startsWith('/company-finance/department')) {
            title = 'Departmental Review';
          } else if (state.uri.path == '/company-finance/reports') {
            title = 'Reports Center';
          } else if (state.uri.path.startsWith('/company-finance/sales/')) {
            title = 'Sales Reports';
          } else if (state.uri.path == '/company-finance/assets') {
            title = 'Company Assets';
          } else if (state.uri.path.startsWith('/company-finance/bank-balance')) {
            title = 'Bank & Cash Balance';
          } else if (state.uri.path == '/company-finance/depreciation') {
            title = 'Depreciation';
          } else if (state.uri.path == '/company-finance/chart') {
            title = 'Chart of Accounts';
          } else if (state.uri.path == '/company-finance/journal') {
            title = 'Journal';
          } else if (state.uri.path == '/company-finance/trial-balance') {
            title = 'Trial Balance';
          } else if (state.uri.path == '/company-finance/inventory-valuation') {
            title = 'Inventory Valuation';
          } else if (state.uri.path == '/company-finance/cash-flow') {
            title = 'Cash Flow Statement';
          } else if (state.uri.path == '/company-finance/expenses-by-category') {
            title = 'Expenses by Category';
          } else if (state.uri.path == '/company-finance/ledger') {
            title = 'General Ledger';
          } else if (state.uri.path == '/company-finance/profit-loss') {
            title = 'Profit & Loss';
          } else if (state.uri.path == '/company-finance/balance-sheet') {
            title = 'Balance Sheet';
          } else if (state.uri.path == '/company-finance/aging') {
            title = 'Receivables & Payables';
          } else if (state.uri.path == '/company-finance/reconciliation') {
            title = 'Bank Reconciliation';
          } else if (state.uri.path == '/company-finance/gstr3b') {
            title = 'GSTR-3B Summary';
          } else if (state.uri.path == '/company-finance/tds') {
            title = 'TDS Summary';
          } else if (state.uri.path == '/company-finance/gst') {
            title = 'GST';
          } else if (state.uri.path == '/company-finance/tax-filings') {
            title = 'GST / TDS Filings';
          } else if (state.uri.path == '/sales/home') {
            title = 'My Dashboard';
          } else if (state.uri.path == '/sales/leads') {
            title = 'Sales Workspace';
          } else if (state.uri.path.startsWith('/sales/leads/')) {
            title = 'Lead Details';
          } else if (state.uri.path == '/fleet/vehicles') {
            title = 'Fleet Vehicles';
          } else if (state.uri.path == '/fleet/drivers') {
            title = 'Fleet Drivers';
          } else if (state.uri.path == '/fleet/assignments') {
            title = 'Fleet Assignments';
          } else if (state.uri.path == '/fleet/fuel') {
            title = 'Fleet Expenses';
          } else if (state.uri.path == '/fleet/accidents') {
            title = 'Accident Claims';
          } else if (state.uri.path == '/fleet/completed-works') {
            title = 'Completed Works';
          } else if (state.uri.path == '/fleet/km-report') {
            title = 'Km Report';
          } else if (state.uri.path == '/fleet/day-sheet') {
            title = 'Day Sheet';
          } else if (state.uri.path == '/fleet/gps-check') {
            title = 'GPS Km Check';
          } else if (state.uri.path == '/driver/day') {
            title = 'My Day';
          } else if (state.uri.path == '/fleet/service-reminders') {
            title = 'Service Reminders';
          } else if (state.uri.path == '/driver/jobs') {
            title = 'Driver Dashboard';
          } else if (state.uri.path == '/driver/works') {
            title = 'Driver Works';
          } else if (state.uri.path == '/driver/expenses') {
            title = 'Add Expense';
          } else if (state.uri.path == '/inventory') {
            title = 'Inventory Dashboard';
          } else if (state.uri.path == '/inventory/stock') {
            title = 'Stock List';
          } else if (state.uri.path == '/inventory/kits') {
            title = 'Staff Kits';
          } else if (state.uri.path == '/inventory/alerts') {
            title = 'Restock Alerts';
          } else if (state.uri.path == '/inventory/expiry') {
            title = 'Expiry Tracker';
          } else if (state.uri.path == '/inventory/reports') {
            title = 'Inventory Reports';
          } else if (state.uri.path == '/inventory/purchases') {
            title = 'Purchases';
          } else if (state.uri.path == '/inventory/vendors') {
            title = 'Vendors';
          } else if (state.uri.path == '/inventory/my') {
            title = 'My Inventory';
          } else if (state.uri.path == '/accounts/dashboard') {
            title = 'Accounts Dashboard';
          } else if (state.uri.path == '/accounts/operations-dashboard') {
            title = 'Operations Dashboard';
          } else if (state.uri.path == '/accounts/administrative-dashboard') {
            title = 'Administrative Dashboard';
          } else if (state.uri.path == '/accounts/reports') {
            title = 'Uploaded Reports';
          } else if (state.uri.path == '/accounts/artist-collections') {
            title = 'Artist Collections';
          } else if (state.uri.path == '/accounts/invoices') {
            title = 'Invoices';
          } else if (state.uri.path == '/accounts/bills') {
            title = 'Bills & Payables';
          } else if (state.uri.path == '/accounts/fleet-expenses') {
            title = 'Fleet Expenses';
          } else if (state.uri.path == '/accounts/work-profit') {
            title = 'Work Profit';
          } else if (state.uri.path == '/associate-works') {
            title = 'Associate Works';
          } else if (state.uri.path == '/associate-works/temp-staff') {
            title = 'Convert Temporary Staff';
          } else if (state.uri.path == '/accounts/admin-expenses') {
            title = 'Administrative Expenses';
          } else if (state.uri.path == '/accounts/transactions') {
            title = 'Cash In / Out';
          } else if (state.uri.path == '/accounts/subscriptions') {
            title = 'Software & Subscriptions';
          } else if (state.uri.path == '/accounts/sales-returns') {
            title = 'Sales Returns / Credit Notes';
          } else if (state.uri.path == '/accounts/hra') {
            title = 'HRA · House Rent Allowance';
          } else if (state.uri.path == '/website') {
            title = 'Team N Website';
          } else if (state.uri.path.startsWith('/website/')) {
            title = 'Team N Website';
          } else if (state.uri.path == '/marketing/dashboard') {
            title = 'Marketing Intelligence';
          } else if (state.uri.path == '/marketing/team') {
            title = 'Team Dashboard';
          } else if (state.uri.path == '/marketing/socials') {
            title = 'Socials';
          } else if (state.uri.path == '/marketing/portfolio') {
            title = 'Portfolio Management';
          } else if (state.uri.path == '/marketing/coordinations') {
            title = 'Coordinations';
          } else if (state.uri.path == '/marketing/strategies') {
            title = 'Strategies & Developments';
          } else if (state.uri.path == '/marketing/weekly') {
            title = 'Marketing Weekly Report';
          } else if (state.uri.path == '/marketing/eod') {
            title = 'Marketing EOD & Team Log';
          } else if (state.uri.path == '/marketing/competitors') {
            title = 'Competitors';
          } else if (state.uri.path == '/marketing/scores') {
            title = 'Weekly Growth Score';
          } else if (state.uri.path == '/marketing/insights') {
            title = 'Marketing Insights';
          } else if (state.uri.path == '/marketing/analytics') {
            title = 'Marketing Analytics';
          } else if (state.uri.path == '/marketing/calendar') {
            title = 'Sales Calendar';
          } else if (state.uri.path == '/marketing/leads-report') {
            title = 'Leads Report';
          } else if (state.uri.path == '/marketing/campaigns') {
            title = 'Campaigns';
          } else if (state.uri.path == '/marketing/meta' || state.uri.path == '/marketing/meta-leads') {
            title = 'Meta';
          } else if (state.uri.path == '/marketing/markets') {
            title = 'Countries & Cities';
          } else if (state.uri.path == '/marketing/clients') {
            title = 'Clients & Reviews';
          } else if (state.uri.path == '/marketing/re-engagement') {
            title = 'Client Re-engagement';
          } else if (state.uri.path == '/marketing/content/dashboard') {
            title = 'Content Dashboard';
          } else if (state.uri.path == '/marketing/content/calendar') {
            title = 'Content Calendar';
          } else if (state.uri.path == '/it/roadmap') {
            title = 'Roadmap';
          } else if (state.uri.path == '/it/my-tasks' || state.uri.path == '/my-tasks') {
            title = 'My Tasks';
          } else if (state.uri.path == '/backup') {
            title = 'Backup Data';
          } else if (state.uri.path == '/portfolio') {
            title = 'My Portfolio';
          } else if (state.uri.path == '/artist-gallery') {
            title = 'Artist Gallery';
          } else if (state.uri.path == '/reel-reviews') {
            title = 'Reels to review';
          } else if (state.uri.path == '/portfolio-submissions') {
            title = 'Videos from artists';
          } else if (state.uri.path == '/ready-to-post') {
            title = 'Ready to post';
          } else if (state.uri.path == '/client-media') {
            title = 'Client photos';
          } else if (state.uri.path == '/review-panel') {
            title = 'Review panel';
          } else if (state.uri.path == '/finance') {
            title = 'Artist Finance';
          } else if (state.uri.path == '/works') {
            title = 'My Works';
          } else if (state.uri.path == '/notifications') {
            title = 'Notifications';
          } else if (state.uri.path == '/profile') {
            title = 'My Profile';
          } else if (state.uri.path == '/settings/departments') {
            title = 'Departments';
          } else if (state.uri.path == '/settings') {
            title = 'Settings';
          } else if (state.uri.path == '/trials') {
            title = 'Trials Calendar';
          } else if (state.uri.path == '/trials/list') {
            title = 'Studio Trials';
          } else if (state.uri.path.startsWith('/trials/')) {
            title = 'Manage Trial';
          } else if (state.uri.path == '/trial-packages') {
            title = 'Trial Packages';
          } else if (state.uri.path == '/consultations') {
            title = 'Calendar';
          } else if (state.uri.path == '/consultations/list') {
            title = 'Calendar';
          } else if (state.uri.path == '/consultations/dashboard') {
            title = 'Dashboard';
          } else if (state.uri.path == '/consultations/new') {
            title = 'Schedule Call';
          } else if (state.uri.path.startsWith('/consultations/')) {
            title = 'Call';
          } else if (state.uri.path == '/stylist/clients') {
            title = 'Clients';
          } else if (state.uri.path == '/stylist/royal') {
            title = 'Royal Clients';
          } else if (state.uri.path == '/stylist/clients/new') {
            title = 'New Client';
          } else if (state.uri.path.startsWith('/stylist/clients/')) {
            title = 'Client';
          }

          // Android back handling for the whole shell. Sidebar navigation uses
          // context.go (which replaces the stack), so without this the system
          // back button exits the app from any inner page (e.g. finance
          // reports). Here: pop a genuinely-pushed route; otherwise return to
          // the dashboard; only exit when already at the dashboard. A screen
          // with its own PopScope (calendar/trials) still handles back first.
          return PopScope(
            canPop: state.uri.path == '/' && !context.canPop(),
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return;
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/');
              }
            },
            child: HelpAssistantOverlay(
                // nothing over the artist's Reels but the video and its ☰
                hidden: state.uri.path == '/reels',
                child: MainLayout(title: title, child: child)),
          );
        },
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/ceo',
            builder: (context, state) => const CeoHomeScreen(),
          ),
          GoRoute(
            path: '/ceo/decisions',
            builder: (context, state) => deskFromUri(state.uri),
          ),
          GoRoute(
            path: '/ceo/rules',
            builder: (context, state) => const DecisionRulesScreen(),
          ),
          GoRoute(
            path: '/artist-head',
            builder: (context, state) => const ArtistHeadDashboardScreen(),
          ),
          GoRoute(
            path: '/work-time',
            builder: (context, state) => const WorkTimeReportScreen(),
          ),
          GoRoute(
            path: '/artist-head/artists',
            builder: (context, state) => const ArtistDirectoryScreen(),
          ),
          // the head's reviews of the artists' work (the Artist Head, the Creative Director, management)
          GoRoute(
            path: '/artist-head/reviews',
            builder: (context, state) => const HeadReviewsScreen(),
          ),
          // every artist's finished work, and its two ways in: Instagram (Meta) and Dropbox links
          GoRoute(
            path: '/artist-gallery',
            builder: (context, state) => const ArtistGalleryScreen(),
          ),
          // the reel review panel: the reels given to the signed-in reviewer (any department), and who reviews / the results
          GoRoute(
            path: '/reel-reviews',
            builder: (context, state) => const ReelReviewsScreen(),
          ),
          GoRoute(
            path: '/review-panel',
            builder: (context, state) => const ReviewPanelScreen(),
          ),
          // the videos artists sent the Creative Director: approve into Reels, or send back (locked for the artist, with why)
          GoRoute(
            path: '/portfolio-submissions',
            builder: (context, state) => const SubmissionsScreen(),
          ),
          // the approved videos Marketing posts on Instagram, with the credits, the bride's OK and a draft caption
          GoRoute(
            path: '/ready-to-post',
            builder: (context, state) => const ReadyToPostScreen(),
          ),
          // the photos / videos brides sent through their upload link (Marketing is told when they come in)
          GoRoute(
            path: '/client-media',
            builder: (context, state) => const ClientMediaScreen(),
          ),
          // the artist login's first screen: Reels (its ☰ opens the whole app's menu)
          GoRoute(
            path: '/reels',
            builder: (context, state) => const ReelsHomeScreen(),
          ),
          // the artist's portfolio: All · My Works · Other Artists · Reviews (?tab=works|others|reviews)
          GoRoute(
            path: '/portfolio',
            builder: (context, state) => ArtistPortfolioScreen(
              initialTab: switch (state.uri.queryParameters['tab']) { 'others' => 1, 'reviews' => 2, 'works' => 3, _ => 0 },
            ),
          ),
          GoRoute(
            path: '/artist-head/artist/:id',
            builder: (context, state) => ArtistProfileScreen(
              artistId: state.pathParameters['id'] ?? '',
            ),
          ),
          // We will add other routes here as we build them.
          GoRoute(
            path: '/clients',
            builder: (context, state) => const ClientsDirectoryScreen(),
          ),

          GoRoute(
            path: '/client/:id',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? '';
              return ClientProfileScreen(clientId: id);
            },
          ),
          GoRoute(
            path: '/calendar',
            builder: (context, state) => CalendarScreen(
              initialFocusDate: _parseCalendarFocusDate(
                state.uri.queryParameters['date'],
              ),
              initialArtistId: state.uri.queryParameters['artistId'],
            ),
          ),
          GoRoute(
            path: '/works',
            builder: (context, state) => const ArtistWorksScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/services',
            builder: (context, state) => const ServicesManagementScreen(),
          ),
          GoRoute(
            path: '/services/add',
            builder: (context, state) => AddServiceScreen(
              packageId: state.uri.queryParameters['id'],
            ),
          ),
          GoRoute(
            path: '/services/detail',
            builder: (context, state) => PackageDetailScreen(
              packageId: state.uri.queryParameters['id'] ?? '',
            ),
          ),
          GoRoute(
            path: '/booking-intel',
            builder: (context, state) => BookingIntelScreen(initialTab: state.uri.queryParameters['tab'] ?? ''),
          ),
          GoRoute(
            path: '/services/regions',
            builder: (context, state) => const GeographyScreen(), // 2026-12-02: the tree + details screen
          ),
          GoRoute(
            path: '/services/addons',
            builder: (context, state) => const AddonServicesManagementScreen(),
          ),
          GoRoute(
            path: '/services/coupons',
            builder: (context, state) => const CouponsManagementScreen(),
          ),
          GoRoute(
            path: '/staff',
            builder: (context, state) => const StaffManagementScreen(),
          ),
          GoRoute(
            path: '/staff/:id',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? '';
              final extra = state.extra;
              return StaffDetailsPage(
                employeeId: id,
                initialEmployee: extra is Employee ? extra : null,
              );
            },
          ),
          GoRoute(
            path: '/hr/salaries',
            builder: (context, state) => const HRSalariesScreen(),
          ),
          GoRoute(
            path: '/hr/slots',
            builder: (context, state) => const SlotManagementScreen(),
          ),
          GoRoute(
            path: '/hr/slot-capacity',
            builder: (context, state) => const SlotCapacityScreen(),
          ),
          GoRoute(
            path: '/hr/attendance',
            builder: (context, state) => const AttendanceSummaryScreen(),
          ),
          GoRoute(
            path: '/hr/evaluation',
            builder: (context, state) => const HrEvaluationScreen(),
          ),
          GoRoute(
            path: '/hr/home',
            builder: (context, state) => const HrHomeScreen(),
          ),
          GoRoute(
            path: '/hr/my-payslips',
            builder: (context, state) => const MyPayslipsScreen(),
          ),
          // the signed-in employee's own trainings — where the training notification leads (2026-12-08)
          GoRoute(
            path: '/hr/my-training',
            builder: (context, state) => const MyTrainingScreen(),
          ),
          GoRoute(
            path: '/hr/leave',
            builder: (context, state) => const HrLeaveScreen(),
          ),
          GoRoute(
            path: '/hr/approvals',
            builder: (context, state) => const HrApprovalsScreen(),
          ),
          GoRoute(
            path: '/hr/designations',
            builder: (context, state) => const HrDesignationsScreen(),
          ),
          GoRoute(
            path: '/hr/org',
            builder: (context, state) => const HrOrgScreen(),
          ),
          GoRoute(
            path: '/hr/files',
            builder: (context, state) => const HrFilesScreen(),
          ),
          GoRoute(
            path: '/hr/logins',
            builder: (context, state) => const HrLoginsScreen(),
          ),
          GoRoute(
            path: '/hr/shift',
            builder: (context, state) => const HrShiftScreen(),
          ),
          GoRoute(
            path: '/hr/timesheet',
            builder: (context, state) => const HrTimesheetScreen(),
          ),
          GoRoute(
            path: '/hr/regularization',
            builder: (context, state) => const HrRegularizationScreen(),
          ),
          GoRoute(
            path: '/hr/recruitment',
            builder: (context, state) => const HrRecruitmentScreen(),
          ),
          GoRoute(
            path: '/hr/onboarding',
            builder: (context, state) => const HrOnboardingScreen(),
          ),
          GoRoute(
            path: '/hr/assets',
            builder: (context, state) => const HrAssetsScreen(),
          ),
          GoRoute(
            path: '/hr/offboarding',
            builder: (context, state) => const HrOffboardingScreen(),
          ),
          GoRoute(
            path: '/hr/reimbursements',
            builder: (context, state) => const HrReimbursementScreen(),
          ),
          GoRoute(
            path: '/hr/travel',
            builder: (context, state) => const HrTravelScreen(),
          ),
          GoRoute(
            path: '/hr/compensation',
            builder: (context, state) => const HrCompensationScreen(),
          ),
          GoRoute(
            path: '/hr/engagement',
            builder: (context, state) => const HrEngagementScreen(),
          ),
          GoRoute(
            path: '/hr/lms',
            builder: (context, state) => HrLmsScreen(initialTab: state.uri.queryParameters['tab']),
          ),
          // the photos / videos rejected from the portfolio, the artists and assistants on them, their training (2026-12-08)
          GoRoute(
            path: '/hr/artist-training',
            builder: (context, state) => const ArtistTrainingScreen(),
          ),
          GoRoute(
            path: '/hr/grievance',
            builder: (context, state) => const HrGrievanceScreen(),
          ),
          GoRoute(
            path: '/hr/letters',
            builder: (context, state) => const HrLettersScreen(),
          ),
          GoRoute(
            path: '/hr/analytics',
            builder: (context, state) => const HrAnalyticsScreen(),
          ),
          GoRoute(
            path: '/hr/policies',
            builder: (context, state) => const HrPoliciesScreen(),
          ),
          GoRoute(
            path: '/hr/department-scoring',
            builder: (context, state) => const HrDepartmentScoringScreen(),
          ),
          GoRoute(
            path: '/accounts/attendance-payroll',
            builder: (context, state) => const AttendancePayrollScreen(),
          ),
          GoRoute(
            path: '/accounts/sales-returns',
            builder: (context, state) => const SalesReturnsScreen(),
          ),
          GoRoute(
            path: '/accounts/hra',
            builder: (context, state) => const HraScreen(),
          ),
          GoRoute(
            path: '/sales',
            builder: (context, state) => const SalesBookingsScreen(),
          ),
          GoRoute(
            path: '/sales/monthly',
            // ?basis=booked&from=YYYY-MM-DD&to=YYYY-MM-DD — opened from the Sales Dashboard's "Bookings made" on the same days
            builder: (context, state) => MonthlyBookingsScreen(
              initialBasis: state.uri.queryParameters['basis'],
              initialFrom: DateTime.tryParse(state.uri.queryParameters['from'] ?? ''),
              initialTo: DateTime.tryParse(state.uri.queryParameters['to'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/sales/quarterly',
            builder: (context, state) => SalesQuarterlyScreen(
              financialYear:
                  state.uri.queryParameters['fy'] ?? '2026-27',
              dateBasis:
                  state.uri.queryParameters['basis'] ?? 'event_date',
            ),
          ),
          GoRoute(
            path: '/sales/cancelled',
            builder: (context, state) => const CancelledWorksScreen(),
          ),
          GoRoute(
            path: '/sales/booking-map',
            builder: (context, state) => const BookingMapScreen(),
          ),
          GoRoute(
            path: '/sales/targets',
            builder: (context, state) => const SalesTargetsScreen(),
          ),
          GoRoute(
            path: '/sales/report',
            builder: (context, state) => const SalesGoalsReportScreen(),
          ),
          GoRoute(
            path: '/sales/goals',
            builder: (context, state) => const SalesGoalsScreen(),
          ),
          // Same Sales Calendar the Marketing team uses, mounted for Sales too.
          GoRoute(
            path: '/sales/calendar',
            builder: (context, state) => const MarketingCalendarScreen(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: '/sales/home',
            builder: (context, state) => const SalesPersonDashboardScreen(),
          ),
          GoRoute(
            path: '/reports/analyst',
            builder: (context, state) => const FinancialAnalystReportScreen(),
          ),
          GoRoute(
            path: '/sales/leads',
            // ?tab=leads|calendar|quote|slots|invoice opens that workspace tab.
            builder: (context, state) =>
                SalesWorkspaceScreen(initialTab: state.uri.queryParameters['tab']),
          ),
          GoRoute(
            path: '/sales/leads/:id',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? '';
              return LeadDetailsScreen(leadId: id);
            },
          ),
          GoRoute(
            path: '/fleet/vehicles',
            builder: (context, state) => const FleetVehiclesScreen(),
          ),
          GoRoute(
            path: '/fleet/drivers',
            builder: (context, state) => const FleetDriversScreen(),
          ),
          GoRoute(
            path: '/fleet/assignments',
            builder: (context, state) => const FleetAssignmentsScreen(),
          ),
          GoRoute(
            path: '/fleet/fuel',
            builder: (context, state) => const FuelExpensesScreen(),
          ),
          GoRoute(
            path: '/fleet/accidents',
            builder: (context, state) => const FleetAccidentsScreen(),
          ),
          GoRoute(
            path: '/fleet/completed-works',
            builder: (context, state) => const FleetCompletedWorksScreen(),
          ),
          GoRoute(
            path: '/fleet/km-report',
            builder: (context, state) => const FleetKmReportScreen(),
          ),
          GoRoute(
            path: '/fleet/gps-check',
            builder: (context, state) => const FleetGpsCheckScreen(),
          ),
          GoRoute(
            path: '/fleet/day-sheet',
            // ?driverId=…&date=YYYY-MM-DD opens straight on that driver's day
            // (the link from Accounts' fleet expenses).
            builder: (context, state) => FleetDaySheetScreen(
              initialDriverId: state.uri.queryParameters['driverId'],
              initialDay: DateTime.tryParse(state.uri.queryParameters['date'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/fleet/service-reminders',
            builder: (context, state) => const FleetServiceRemindersScreen(),
          ),
          GoRoute(
            path: '/accounts/dashboard',
            builder: (context, state) => const CombinedAccountsDashboardScreen(),
          ),
          GoRoute(
            path: '/accounts/transactions',
            builder: (context, state) => const CashTransactionsScreen(),
          ),
          GoRoute(
            path: '/accounts/reports',
            builder: (context, state) => const AccountsReportsScreen(),
          ),
          GoRoute(
            path: '/accounts/operations-dashboard',
            builder: (context, state) => const OperationsDashboardScreen(),
          ),
          GoRoute(
            path: '/accounts/administrative-dashboard',
            builder: (context, state) => const AdministrativeDashboardScreen(),
          ),
          GoRoute(
            path: '/accounts/bills',
            builder: (context, state) => const AccountsBillsScreen(),
          ),
          GoRoute(
            path: '/accounts/fleet-expenses',
            builder: (context, state) =>
                const AccountsFleetExpensesScreen(),
          ),
          GoRoute(
            path: '/accounts/work-profit',
            builder: (context, state) => const WorkProfitScreen(),
          ),
          GoRoute(
            path: '/associate-works',
            builder: (context, state) => const AssociateWorksScreen(),
          ),
          GoRoute(
            path: '/associate-works/temp-staff',
            builder: (context, state) => const TempStaffConvertScreen(),
          ),
          GoRoute(
            path: '/accounts/admin-expenses',
            builder: (context, state) =>
                const AdministrativeExpensesScreen(),
          ),
          GoRoute(
            path: '/accounts/subscriptions',
            builder: (context, state) =>
                const AdministrativeSubscriptionsScreen(),
          ),
          GoRoute(
            path: '/accounts/admin-salaries',
            builder: (context, state) =>
                const AdministrativeSalariesScreen(),
          ),
          GoRoute(
            path: '/accounts/operations-salaries',
            builder: (context, state) =>
                const OperationsSalariesScreen(),
          ),
          // ── Team N Website (public site CMS) ────────────────────────
          GoRoute(
            path: '/website',
            builder: (context, state) => WebsiteHomeScreen(
                initialTab: state.uri.queryParameters['tab'] ?? ''),
          ),
          GoRoute(
            path: '/website/gallery',
            builder: (context, state) => const WebsiteGalleryScreen(),
          ),
          GoRoute(
            path: '/website/packages',
            builder: (context, state) => const WebsitePackagesScreen(),
          ),
          GoRoute(
            path: '/website/enquiries',
            builder: (context, state) => const WebsiteEnquiriesScreen(),
          ),
          GoRoute(
            path: '/website/section/:key',
            builder: (context, state) =>
                SectionEditorScreen(sectionKey: state.pathParameters['key'] ?? ''),
          ),
          // ── Marketing (Competitor Intelligence) ──────────────────────
          GoRoute(
            path: '/marketing/dashboard',
            builder: (context, state) => const MarketingDashboardScreen(),
          ),
          GoRoute(
            path: '/marketing/team',
            builder: (context, state) => TeamDashboardScreen(initialTab: state.uri.queryParameters['tab'] ?? 'overview'),
          ),
          GoRoute(
            path: '/marketing/coordinations',
            builder: (context, state) => CoordinationsScreen(initialTab: state.uri.queryParameters['tab'] ?? 'overview'),
          ),
          GoRoute(
            path: '/marketing/strategies',
            builder: (context, state) => StrategiesScreen(initialTab: state.uri.queryParameters['tab'] ?? 'overview'),
          ),
          GoRoute(
            path: '/marketing/weekly',
            builder: (context, state) => const WeeklyReportScreen(),
          ),
          GoRoute(
            path: '/marketing/creative',
            builder: (context, state) => const CreativeDirectorScreen(),
          ),
          GoRoute(
            path: '/marketing/portfolio',
            builder: (context, state) => PortfolioScreen(initialTab: state.uri.queryParameters['tab'] ?? 'planner'),
          ),
          GoRoute(
            path: '/marketing/socials',
            builder: (context, state) => SocialsScreen(initialTab: state.uri.queryParameters['tab'] ?? 'overview'),
          ),
          GoRoute(
            path: '/marketing/eod',
            // ?tab= picks the tab (the sidebar's "Setup" link); a new tab from a link starts the screen afresh on it
            builder: (context, state) {
              final q = state.uri.queryParameters;
              final tab = q['tab'] ?? '';
              return MarketingEodScreen(key: ValueKey('eod-$tab-${q['date']}-${q['member']}'), initialTab: tab, initialDate: q['date'], initialMemberId: q['member']);
            },
          ),
          GoRoute(
            path: '/marketing/competitors',
            builder: (context, state) => const CompetitorsScreen(),
          ),
          GoRoute(
            path: '/marketing/scores',
            builder: (context, state) => const GrowthScoresScreen(),
          ),
          GoRoute(
            path: '/marketing/insights',
            builder: (context, state) => const MarketingInsightsScreen(),
          ),
          GoRoute(
            path: '/marketing/analytics',
            builder: (context, state) => const MarketingAnalyticsScreen(),
          ),
          GoRoute(
            path: '/marketing/calendar',
            builder: (context, state) => const MarketingCalendarScreen(),
          ),
          GoRoute(
            path: '/marketing/leads-report',
            builder: (context, state) => LeadReportScreen(initialTab: state.uri.queryParameters['tab'] ?? 'overview'),
          ),
          GoRoute(
            path: '/marketing/campaigns',
            builder: (context, state) => CampaignHubScreen(initialTab: state.uri.queryParameters['tab'] ?? 'overview'),
          ),
          GoRoute(
            path: '/marketing/meta',
            builder: (context, state) => MetaScreen(initialTab: state.uri.queryParameters['tab'] ?? 'spend'),
          ),
          GoRoute(
            // the first address of the Lead Ads screen: still opens it
            path: '/marketing/meta-leads',
            builder: (context, state) => const MetaScreen(initialTab: 'leads'),
          ),
          GoRoute(
            path: '/marketing/markets',
            builder: (context, state) => const MarketsScreen(),
          ),
          GoRoute(
            path: '/marketing/clients',
            builder: (context, state) => const MarketingClientsScreen(),
          ),
          GoRoute(
            path: '/marketing/re-engagement',
            builder: (context, state) => const MarketingReEngagementScreen(),
          ),
          // ── Marketing → Content Planning ─────────────────────────────
          GoRoute(
            path: '/marketing/content/dashboard',
            builder: (context, state) => const ContentDashboardScreen(),
          ),
          GoRoute(
            path: '/marketing/content/calendar',
            builder: (context, state) => const ContentCalendarScreen(),
          ),
          // ── Inventory ────────────────────────────────────────────────
          GoRoute(
            path: '/inventory',
            builder: (context, state) => const InventoryDashboardScreen(),
          ),
          GoRoute(
            path: '/inventory/stock',
            builder: (context, state) => const InventoryStockScreen(),
          ),
          GoRoute(
            path: '/inventory/kits',
            builder: (context, state) => const InventoryKitsScreen(),
          ),
          GoRoute(
            path: '/inventory/alerts',
            builder: (context, state) => const InventoryAlertsScreen(),
          ),
          GoRoute(
            path: '/inventory/expiry',
            builder: (context, state) => const InventoryExpiryScreen(),
          ),
          GoRoute(
            path: '/inventory/reports',
            builder: (context, state) => const InventoryReportsScreen(),
          ),
          GoRoute(
            path: '/inventory/purchases',
            builder: (context, state) => const InventoryPurchasesScreen(),
          ),
          GoRoute(
            path: '/inventory/vendors',
            builder: (context, state) => const InventoryVendorsScreen(),
          ),
          GoRoute(
            path: '/inventory/my',
            builder: (context, state) => const ArtistInventoryScreen(),
          ),
          GoRoute(
            path: '/accounts/artist-collections',
            builder: (context, state) => const AccountsCollectionsScreen(),
          ),
          GoRoute(
            path: '/accounts/artist-payouts',
            builder: (context, state) => const ArtistPayoutsScreen(),
          ),
          GoRoute(
            path: '/accounts/budget',
            builder: (context, state) => const AccountsBudgetScreen(),
          ),
          GoRoute(
            path: '/accounts/invoices',
            builder: (context, state) => const AccountsInvoicesScreen(),
          ),
          GoRoute(
            path: '/trials',
            builder: (context, state) => const TrialsCalendarScreen(),
          ),
          GoRoute(
            path: '/trials/list',
            builder: (context, state) => const TrialsScreen(),
          ),
          GoRoute(
            path: '/trials/:id',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? 'new';
              return ManageTrialScreen(trialId: id);
            },
          ),
          GoRoute(
            path: '/trial-packages',
            builder: (context, state) => const TrialPackagesScreen(),
          ),
          GoRoute(
            path: '/consultations',
            builder: (context, state) => ConsultationsCalendarScreen(
              // Keyed by view so ?view=week (from the list view) opens the week.
              key: ValueKey('calendar-${state.uri.queryParameters['view'] ?? 'month'}'),
              initialView: state.uri.queryParameters['view'] ?? 'month',
            ),
          ),
          GoRoute(
            path: '/consultations/list',
            builder: (context, state) => const ConsultationsListScreen(),
          ),
          GoRoute(
            path: '/consultations/dashboard',
            builder: (context, state) => const ConsultationsDashboardScreen(),
          ),
          GoRoute(
            path: '/consultations/new',
            builder: (context, state) =>
                ConsultationFormScreen(
                  leadId: state.uri.queryParameters['leadId'],
                  clientId: state.uri.queryParameters['clientId'],
                  initialDay: parseDay(state.uri.queryParameters['date'] ?? ''),
                ),
          ),
          // Stylist client files ('new' before ':id').
          GoRoute(
            path: '/stylist/clients',
            builder: (context, state) => const StylistClientsScreen(),
          ),
          // Team N Royal bookings (stylist included) to take as clients.
          GoRoute(
            path: '/stylist/royal',
            builder: (context, state) => const RoyalClientsScreen(),
          ),
          GoRoute(
            path: '/stylist/clients/new',
            builder: (context, state) =>
                StylistClientFormScreen(returnToCaller: state.uri.queryParameters['pick'] == '1'),
          ),
          GoRoute(
            path: '/stylist/clients/:id',
            builder: (context, state) => StylistClientScreen(clientId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/stylist/clients/:id/edit',
            builder: (context, state) => StylistClientFormScreen(clientId: state.pathParameters['id']),
          ),
          GoRoute(
            path: '/consultations/:id',
            builder: (context, state) =>
                ConsultationDetailScreen(consultationId: state.pathParameters['id'] ?? ''),
          ),
          // After-call details; ?complete=1 also marks a scheduled call completed.
          GoRoute(
            path: '/consultations/:id/details',
            builder: (context, state) => AfterCallFormScreen(
              consultationId: state.pathParameters['id'] ?? '',
              complete: state.uri.queryParameters['complete'] == '1',
            ),
          ),
          GoRoute(
            path: '/booking/add',
            builder: (context, state) => const AddBookingScreen(),
          ),
          GoRoute(
            path: '/booking/requests',
            builder: (context, state) => const BookingRequestsScreen(),
          ),
          GoRoute(
            path: '/booking/manage/:id',
            builder: (context, state) => ManageBookingScreen(
              bookingId: state.pathParameters['id'] ?? '1042',
              bookingEntryId: state.uri.queryParameters['entry'],
            ),
          ),
          GoRoute(
            path: '/finance',
            builder: (context, state) => const ArtistFinanceScreen(),
          ),
          GoRoute(
            path: '/company-reports',
            builder: (context, state) => const CompanyReportsScreen(),
          ),
          GoRoute(
            path: '/reviews',
            builder: (context, state) => const ReviewsScreen(),
          ),
          GoRoute(
            path: '/client-chat',
            builder: (context, state) => const ClientChatInboxPage(),
          ),
          GoRoute(
            path: '/client-chat/:id',
            builder: (context, state) => ClientChatThreadPage(
              conversationId: state.pathParameters['id'] ?? '',
            ),
          ),
          // Internal staff mail (Gmail-style, never leaves the CRM)
          GoRoute(
            path: '/mail',
            builder: (context, state) => MailHomePage(initialFolder: state.uri.queryParameters['folder']),
          ),
          GoRoute(
            path: '/mail/thread/:id',
            builder: (context, state) => MailThreadPage(threadId: state.pathParameters['id'] ?? ''),
          ),
          // Community: private team groups (members only)
          GoRoute(path: '/community', builder: (context, state) => const CommunityPage()),
          GoRoute(
            path: '/community/:id',
            builder: (context, state) => CommunityPage(groupId: state.pathParameters['id']),
          ),
          GoRoute(
            path: '/app-clients',
            builder: (context, state) => const AppClientsInboxPage(),
          ),
          // ── the smart booking allocation ──
          GoRoute(
            path: '/booking/allocation',
            builder: (context, state) => AllocationBoardScreen(initialDay: state.uri.queryParameters['date']),
          ),
          GoRoute(
            path: '/booking/cover',
            builder: (context, state) => const CoverScreen(),
          ),
          GoRoute(
            path: '/artist-management',
            builder: (context, state) => const ArtistManagementScreen(),
          ),
          // ── CRM team work ──
          GoRoute(
            path: '/crm/dashboard',
            // the CRM Weekly & Monthly Report (it replaced the old team / queue / cases dashboard, 2026-12-14)
            builder: (context, state) => CrmReportScreen(initialTab: int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0),
          ),
          GoRoute(
            path: '/crm/my-work',
            builder: (context, state) => const CrmMyWorkScreen(),
          ),
          GoRoute(
            path: '/crm/team/:userId',
            builder: (context, state) {
              final from = DateTime.tryParse(state.uri.queryParameters['from'] ?? '');
              final to = DateTime.tryParse(state.uri.queryParameters['to'] ?? '');
              return CrmMyWorkScreen(
                key: ValueKey(state.pathParameters['userId']),
                memberId: state.pathParameters['userId'],
                initialRange: from != null && to != null ? ReportRange(from: from, to: to, preset: ReportPreset.custom) : null,
              );
            },
          ),
          GoRoute(
            path: '/crm/cases',
            builder: (context, state) => const CrmCasesScreen(),
          ),
          GoRoute(
            path: '/crm/cases/:id',
            builder: (context, state) => CrmCaseScreen(caseId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/crm/verification',
            builder: (context, state) => ClientVerificationScreen(initialStatus: state.uri.queryParameters['status'] ?? 'pending'),
          ),
          GoRoute(
            path: '/crm/re-engagement',
            builder: (context, state) => const CrmReEngagementScreen(),
          ),
          GoRoute(
            path: '/crm/weekly',
            // the CRM report's weekly form (the old weekly report screen is replaced)
            builder: (context, state) => CrmReportScreen(initialTab: 1, initialWeek: state.uri.queryParameters['week'] ?? ''),
          ),
          GoRoute(
            path: '/crm/month-end',
            builder: (context, state) => const DepartmentReportScreen(dept: 'crm'),
          ),
          GoRoute(
            path: '/app-clients/:id',
            builder: (context, state) => AppClientDetailPage(
              clientId: state.pathParameters['id'] ?? '',
            ),
          ),
          GoRoute(
            path: '/it/projects',
            builder: (context, state) => const ITProjectsScreen(),
          ),
          GoRoute(
            path: '/it/projects/:id',
            builder: (context, state) {
              return ITProjectScreen(
                projectId: state.pathParameters['id'] ?? '',
                initialIndex: projectTabIndex(state.uri.queryParameters['tab']),
                backRoute: '/it/projects',
              );
            },
          ),
          // Company-wide Projects (Planning) — same Project system, top-level.
          GoRoute(
            path: '/projects',
            // ?mode=monthly opens Monthly objectives (the reminder notifications link there)
            builder: (context, state) => CompanyProjectsScreen(initialMode: state.uri.queryParameters['mode']),
          ),
          GoRoute(
            path: '/projects/:id',
            builder: (context, state) {
              return ITProjectScreen(
                projectId: state.pathParameters['id'] ?? '',
                initialIndex: projectTabIndex(state.uri.queryParameters['tab']),
                backRoute: '/projects',
              );
            },
          ),
          GoRoute(
            path: '/it/roadmap',
            builder: (context, state) => const ITRoadmapScreen(),
          ),
          GoRoute(
            path: '/it/my-tasks',
            builder: (context, state) => const ITMyTasksScreen(),
          ),
          GoRoute(
            path: '/my-tasks',
            builder: (context, state) => const ITMyTasksScreen(),
          ),
          GoRoute(
            path: '/it/tickets',
            builder: (context, state) => const ITTicketsDashboardScreen(),
          ),
          GoRoute(
            path: '/monthly-objectives',
            builder: (context, state) => const MonthlyObjectivesScreen(),
          ),
          GoRoute(
            path: '/project-budgets',
            builder: (context, state) => const ProjectBudgetsScreen(),
          ),
          GoRoute(
            path: '/manpower',
            builder: (context, state) => const ManpowerScreen(),
          ),
          GoRoute(
            path: '/helpdesk',
            builder: (context, state) => const HelpDeskScreen(),
          ),
          GoRoute(
            path: '/helpdesk/tickets/:id',
            builder: (context, state) =>
                TicketDetailScreen(ticketId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(
            path: '/backup',
            builder: (context, state) => const BackupScreen(),
          ),
          GoRoute(
            path: '/finance-head',
            builder: (context, state) => const FinanceHeadDashboardScreen(),
          ),
          GoRoute(
            path: '/company-finance',
            builder: (context, state) => const FinanceDashboardScreen(),
          ),
          GoRoute(
            path: '/company-finance/reports',
            builder: (context, state) => const ReportsCenterScreen(),
          ),
          GoRoute(
            path: '/company-finance/month-end',
            builder: (context, state) => const MonthEndReviewScreen(),
          ),
          GoRoute(
            path: '/company-finance/planning',
            builder: (context, state) => const MonthlyPlanningScreen(),
          ),
          GoRoute(
            path: '/company-finance/decisions',
            builder: (context, state) => Consumer(
              builder: (context, ref, _) => CeoDecisionsScreen(
                initialOpenOnly: state.uri.queryParameters['open'] == 'true',
                canSettle: ref.watch(effectiveAccessProvider).canSettleDecisionLog,
              ),
            ),
          ),
          GoRoute(
            path: '/company-finance/glossary',
            builder: (context, state) => const FinancialGlossaryScreen(),
          ),
          GoRoute(
            path: '/company-finance/department/:dept',
            builder: (context, state) =>
                DepartmentReportScreen(dept: state.pathParameters['dept'] ?? 'sales'),
          ),
          GoRoute(
            path: '/company-finance/sales/by-customer',
            builder: (context, state) => SalesReportScreen(spec: kSalesReportSpecs[kSalesByCustomer]!),
          ),
          GoRoute(
            path: '/company-finance/sales/by-package',
            builder: (context, state) => SalesReportScreen(spec: kSalesReportSpecs[kSalesByPackage]!),
          ),
          GoRoute(
            path: '/company-finance/sales/by-salesperson',
            builder: (context, state) => SalesReportScreen(spec: kSalesReportSpecs[kSalesBySalesperson]!),
          ),
          GoRoute(
            path: '/company-finance/sales/summary',
            builder: (context, state) => SalesReportScreen(spec: kSalesReportSpecs[kSalesSummary]!),
          ),
          GoRoute(
            path: '/company-finance/sales/payments',
            builder: (context, state) => SalesReportScreen(spec: kSalesReportSpecs[kPaymentsByMode]!),
          ),
          GoRoute(
            path: '/company-finance/assets',
            builder: (context, state) => const AssetsScreen(),
          ),
          GoRoute(
            path: '/company-finance/bank-balance',
            builder: (context, state) => const BankBalanceScreen(),
          ),
          // one account's full list of transactions
          GoRoute(
            path: '/company-finance/bank-balance/:accountId/transactions',
            builder: (context, state) => BankTransactionsScreen(accountId: state.pathParameters['accountId'] ?? ''),
          ),
          GoRoute(
            path: '/company-finance/depreciation',
            builder: (context, state) => const DepreciationScreen(),
          ),
          GoRoute(
            path: '/company-finance/chart',
            builder: (context, state) => const ChartOfAccountsScreen(),
          ),
          GoRoute(
            path: '/company-finance/journal',
            builder: (context, state) => JournalVoucherScreen(
              initialSearch: state.uri.queryParameters['q'],
            ),
          ),
          GoRoute(
            path: '/company-finance/trial-balance',
            builder: (context, state) => const TrialBalanceScreen(),
          ),
          GoRoute(
            path: '/company-finance/ledger',
            builder: (context, state) {
              final q = state.uri.queryParameters;
              return LedgerScreen(
                initialAccountId: q['account'],
                initialFrom: DateTime.tryParse(q['from'] ?? ''),
                initialTo: DateTime.tryParse(q['to'] ?? ''),
              );
            },
          ),
          GoRoute(
            path: '/company-finance/profit-loss',
            builder: (context, state) => const ProfitLossScreen(),
          ),
          GoRoute(
            path: '/company-finance/inventory-valuation',
            builder: (context, state) => const InventoryValuationScreen(),
          ),
          GoRoute(
            path: '/company-finance/cash-flow',
            builder: (context, state) => const CashFlowStatementScreen(),
          ),
          GoRoute(
            path: '/company-finance/expenses-by-category',
            builder: (context, state) => const ExpensesByCategoryScreen(),
          ),
          GoRoute(
            path: '/company-finance/balance-sheet',
            builder: (context, state) => const BalanceSheetScreen(),
          ),
          GoRoute(
            path: '/company-finance/aging',
            builder: (context, state) => AgingScreen(
              initialKind: state.uri.queryParameters['kind'] ?? 'receivables',
            ),
          ),
          GoRoute(
            path: '/company-finance/reconciliation',
            builder: (context, state) => const BankReconciliationScreen(),
          ),
          GoRoute(
            path: '/company-finance/gst',
            builder: (context, state) => const GstScreen(),
          ),
          GoRoute(
            path: '/company-finance/tax-filings',
            builder: (context, state) => const TaxFilingsScreen(),
          ),
          GoRoute(
            path: '/company-finance/gstr3b',
            builder: (context, state) => const Gstr3bSummaryScreen(),
          ),
          GoRoute(
            path: '/company-finance/tds',
            builder: (context, state) => const TdsSummaryScreen(),
          ),
          GoRoute(
            path: '/sales/dashboard',
            builder: (context, state) => const SalesDashboardScreen(),
          ),
          GoRoute(
            path: '/sales/dashboard/today',
            builder: (context, state) =>
                const SalesPeriodDetailScreen(mode: 'today'),
          ),
          GoRoute(
            path: '/sales/dashboard/week',
            builder: (context, state) =>
                const SalesPeriodDetailScreen(mode: 'week'),
          ),
          GoRoute(
            path: '/sales/dashboard/day',
            builder: (context, state) => SalesPeriodDetailScreen(
              mode: 'day',
              date: DateTime.tryParse(
                  state.uri.queryParameters['date'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/settings/roles',
            builder: (context, state) => const RolesPermissionsScreen(),
          ),
          GoRoute(
            path: '/settings/departments',
            builder: (context, state) => const DepartmentsScreen(),
          ),
          GoRoute(
            path: '/team/manage',
            builder: (context, state) => const TeamManagementScreen(),
          ),
          GoRoute(
            path: '/driver/jobs',
            builder: (context, state) => const DriverDashboard(),
          ),
          GoRoute(
            path: '/driver/works',
            builder: (context, state) => const DriverWorksScreen(),
          ),
          GoRoute(
            path: '/driver/day',
            builder: (context, state) => const FleetDaySheetScreen(driverMode: true),
          ),
          GoRoute(
            path: '/driver/inspection/:id',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? '';
              return PreTripInspectionScreen(jobId: id);
            },
          ),
          GoRoute(
            path: '/driver/active_job/:id',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? '';
              return ActiveJobScreen(jobId: id); 
            },
          ),
          GoRoute(
            path: '/driver/expenses',
            builder: (context, state) => const DriverAddExpenseScreen(),
          ),
          GoRoute(
            path: '/driver/works/:id/expense',
            builder: (context, state) {
              final id = state.pathParameters['id'] ?? '';
              return DriverAddExpenseScreen(jobId: id);
            },
          ),
        ],
      ),
    ],
  );
});

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
