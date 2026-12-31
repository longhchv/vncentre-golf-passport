import { Outlet, createBrowserRouter, type RouteObject } from 'react-router'
import { PublicLayout } from '@/layouts/PublicLayout'
import { WorkspaceLayout, type NavItem } from '@/layouts/WorkspaceLayout'
import { RequireWorkspace, FullPageSpinner, UpdatingPage } from '@/auth/RequireWorkspace'
import { recoverFromStaleBundle } from '@/lib/appUpdate'
import type { Workspace } from '@/auth/AuthProvider'
import { LandingPage } from '@/pages/LandingPage'
import { LegalPage } from '@/pages/LegalPage'
import { StatusPage } from '@/pages/StatusPage'
import { NotFoundPage } from '@/pages/NotFoundPage'
import { LoginPage } from '@/pages/auth/LoginPage'
import { SignupPage } from '@/pages/auth/SignupPage'
import { ForgotPasswordPage } from '@/pages/auth/ForgotPasswordPage'
import { ResetPasswordPage } from '@/pages/auth/ResetPasswordPage'
import { ChooseWorkspacePage } from '@/pages/auth/ChooseWorkspacePage'
import { WelcomePage } from '@/pages/auth/WelcomePage'
import { AccountPage } from '@/pages/account/AccountPage'
import { ComingSoon } from '@/components/ComingSoon'
import { ReconsentGate } from '@/features/consents/Consents'
import { PassportScanPage } from '@/features/activation/PassportScanPage'
import { ActivatePage } from '@/features/activation/ActivatePage'
import { ClaimPage, InvitePage } from '@/features/activation/ClaimInvitePages'

// Trang của từng không gian tải khi cần (lazy) → trang phụ huynh nhẹ hơn trên 4G (02 mục 6).
type Loader = () => Promise<{ Component: React.ComponentType }>
// Vừa phát hành bản mới mà trình duyệt còn giữ bản cũ: phần code của trang không còn trên máy chủ → hiện "Đang tải bản mới…"
// và tự tải lại, thay cho màn hình lỗi.
const page = <M,>(load: () => Promise<M>, pick: (m: M) => React.ComponentType): Loader => async () => {
  try {
    const m = await load()
    const Component = m ? pick(m) : undefined
    if (Component) return { Component }
  } catch { /* xử lý bên dưới */ }
  recoverFromStaleBundle()
  return { Component: UpdatingPage }
}

// Menu admin theo 02 mục 3.6. Mục chưa làm hiện thẻ "Sắp ra mắt".
const ADMIN_NAV: (NavItem & { lazy?: Loader })[] = [
  { to: '/admin', labelKey: 'admin.nav.dashboard', end: true },
  { to: '/admin/schools', labelKey: 'admin.nav.schools', lazy: page(() => import('@/features/admin/SchoolsPage'), (m) => m.SchoolsPage) },
  { to: '/admin/years', labelKey: 'admin.nav.years', lazy: page(() => import('@/features/admin/AcademicYearsPage'), (m) => m.AcademicYearsPage) },
  { to: '/admin/programs', labelKey: 'admin.nav.programs', lazy: page(() => import('@/features/admin/ProgramsPage'), (m) => m.ProgramsPage) },
  { to: '/admin/class-types', labelKey: 'admin.nav.classTypes', lazy: page(() => import('@/features/admin/ClassTypesPage'), (m) => m.ClassTypesPage) },
  { to: '/admin/classes', labelKey: 'admin.nav.classes', lazy: page(() => import('@/features/admin/ClassesPage'), (m) => m.ClassesPage) },
  { to: '/admin/students', labelKey: 'admin.nav.students', lazy: page(() => import('@/features/admin/StudentsPage'), (m) => m.StudentsPage) },
  { to: '/admin/imports', labelKey: 'admin.nav.imports', lazy: page(() => import('@/features/imports/ImportsPage'), (m) => m.ImportsPage) },
  { to: '/admin/queue', labelKey: 'admin.nav.queue', lazy: page(() => import('@/features/review/ReviewQueuePage'), (m) => m.ReviewQueuePage) },
  // S4 · hàng chờ riêng của hồ sơ nhân sự, không trộn vào F12 (S-R12)
  { to: '/admin/staff-queue', labelKey: 'admin.nav.staffQueue', lazy: page(() => import('@/features/staff/StaffAdmin'), (m) => m.StaffQueuePage) },
  { to: '/admin/passports', labelKey: 'admin.nav.passports', lazy: page(() => import('@/features/passports/PassportsPage'), (m) => m.PassportsPage) },
  { to: '/admin/courses', labelKey: 'admin.nav.courses', lazy: page(() => import('@/features/courses/CoursesPage'), (m) => m.CoursesPage) },
  // Spec 25/26: sân tập & phòng golf 3D (tapgolf.vncentre.net)
  { to: '/admin/venues', labelKey: 'admin.nav.venues', lazy: page(() => import('@/features/venues/VenuesPage'), (m) => m.VenuesPage) },
  { to: '/admin/events', labelKey: 'events.title', lazy: page(() => import('@/features/events/EventsAdmin'), (m) => m.EventsPage) },
  { to: '/admin/league-queue', labelKey: 'admin.nav.leagueQueue', lazy: page(() => import('@/features/league/LeagueQueuePage'), (m) => m.LeagueQueuePage) },
  // Spec 12 mục 7: kho mã VNC (số đẹp, tặng số, bảng giá, nhật ký)
  { to: '/admin/vnc', labelKey: 'admin.nav.vnc', lazy: page(() => import('@/features/vnc/AdminVncPage'), (m) => m.AdminVncPage) },
  // Spec 19: ghi điểm thưởng, sổ điểm, nguồn điểm
  { to: '/admin/rewards', labelKey: 'admin.nav.rewards', lazy: page(() => import('@/features/rewards/RewardRecordPage'), (m) => m.AdminRewardsPage) },
  { to: '/admin/partners', labelKey: 'admin.nav.partners', lazy: page(() => import('@/features/admin/PartnersAdmin'), (m) => m.PartnersAdminPage) },
  // Spec 23: Tập luyện — tổng quan, giáo án, chuẩn thống kê
  { to: '/admin/training', labelKey: 'training.title', lazy: page(() => import('@/features/training/TrainingAdmin'), (m) => m.TrainingAdminPage) },
  { to: '/admin/scholarship', labelKey: 'admin.nav.scholarship', lazy: page(() => import('@/features/admin/ScholarshipItemsPage'), (m) => m.ScholarshipItemsPage) },
  { to: '/admin/grades', labelKey: 'admin.nav.grades', lazy: page(() => import('@/features/admin/GradesAdminPage'), (m) => m.GradesAdminPage) },
  { to: '/admin/certificates', labelKey: 'admin.nav.certificates', lazy: page(() => import('@/features/certificates/CertificatesPage'), (m) => m.CertificatesPage) },
  { to: '/admin/users', labelKey: 'admin.nav.users', lazy: page(() => import('@/features/admin/UsersPage'), (m) => m.UsersPage) },
  { to: '/admin/orders', labelKey: 'admin.nav.orders', lazy: page(() => import('@/features/orders/OrdersPage'), (m) => m.OrdersPage) },
  { to: '/admin/messages', labelKey: 'admin.nav.messages', lazy: page(() => import('@/features/admin/MessagesPage'), (m) => m.MessagesPage) },
  { to: '/admin/settings', labelKey: 'admin.nav.settings', lazy: page(() => import('@/features/admin/SettingsPage'), (m) => m.SettingsPage) },
  { to: '/admin/audit', labelKey: 'admin.nav.audit', lazy: page(() => import('@/features/admin/AuditLogPage'), (m) => m.AuditLogPage) },
]

// Menu HLV (02 mục 3.4). Hàng chờ duyệt và phát hành chứng nhận của HLV trưởng: Bước 9 và 12.
const COACH_NAV: NavItem[] = [
  { to: '/coach', labelKey: 'coach.myClasses', end: true },
  { to: '/coach/scan', labelKey: 'coach.scanPassport' },
  { to: '/coach/rewards', labelKey: 'rewards.record.nav' },
  { to: '/coach/queue', labelKey: 'admin.nav.queue', requireRole: 'head_coach' },
  { to: '/coach/history', labelKey: 'import.tab.course_history', requireRole: 'head_coach' },
  { to: '/coach/certificates', labelKey: 'admin.nav.certificates', requireRole: 'head_coach' },
]

// Cổng quản lý trường (02 mục 3.5)
const SCHOOL_NAV: NavItem[] = [
  { to: '/school', labelKey: 'school.nav.overview', end: true },
  { to: '/school/students', labelKey: 'school.nav.students' },
  { to: '/school/grades', labelKey: 'school.nav.grades' },
  { to: '/school/history', labelKey: 'school.nav.history' },
]

// Menu phụ huynh (02 mục 3.2) — các mục hồ sơ con có từ Bước 7–8.
const PARENT_NAV: NavItem[] = [
  { to: '/app', labelKey: 'parent.nav.home', end: true },
  { to: '/app/notifications', labelKey: 'parent.nav.notifications' },
  { to: '/app/partners', labelKey: 'partners.offers.nav' },
  // Spec 23: Tập luyện (người lớn), chỉ hiện khi training_enabled()
  { to: '/app/training', labelKey: 'training.title', requireFeature: 'training' },
  { to: '/account', labelKey: 'account.title' },
]

// BTC giải SNAG Golf League (spec 14 mục 1.3): tìm VĐV, quét QR thẻ, hồ sơ rút gọn
const LEAGUE_NAV: NavItem[] = [
  { to: '/league', labelKey: 'leagueStaff.nav.search', end: true },
  { to: '/league/scan', labelKey: 'leagueStaff.nav.scan' },
]

// Quầy đối tác Golf Passport Partners (spec 18): quét QR động, nhập hoá đơn, lượt trong ngày
const PARTNER_NAV: NavItem[] = [
  { to: '/partner', labelKey: 'partners.counter.nav', end: true },
  // Spec 27: chủ sân tập tự cập nhật trang trên tapgolf.vncentre.net
  { to: '/partner/venues', labelKey: 'venues.o.nav' },
]

// Nhân viên sự kiện (module 10): danh sách sự kiện → quầy đổi quà
const EVENT_NAV: NavItem[] = [{ to: '/event', labelKey: 'counter.myEvents', end: true }]

// Học viên (F7): chỉ xem hồ sơ của mình
const STUDENT_NAV: NavItem[] = [
  { to: '/me', labelKey: 'studentAccount.myProfile', end: true },
  { to: '/me/compete', labelKey: 'compete.title' },
  // Spec 24: thẻ thử thách, bài về nhà (xem mọi tuổi, tự nhập từ 11 tuổi)
  { to: '/me/training', labelKey: 'training.title', requireFeature: 'training' },
]

const comingSoon: RouteObject[] = [{ index: true, element: <ComingSoon /> }, { path: '*', element: <ComingSoon /> }]

function workspaceRoute(workspace: Workspace, path: string, nav?: NavItem[], children: RouteObject[] = comingSoon): RouteObject {
  return {
    path,
    element: (
      <RequireWorkspace workspace={workspace}>
        {workspace === 'parent' ? (
          // F18: đồng ý lại khi Điều khoản / Chính sách có phiên bản mới
          <ReconsentGate>
            <WorkspaceLayout workspace={workspace} nav={nav} />
          </ReconsentGate>
        ) : (
          <WorkspaceLayout workspace={workspace} nav={nav} />
        )}
      </RequireWorkspace>
    ),
    hydrateFallbackElement: <FullPageSpinner />,
    children,
  }
}

// Sơ đồ màn hình theo 02-dot-1-nen-tang.md mục 3.
export const router = createBrowserRouter([
  {
    element: <PublicLayout />,
    children: [
      { path: '/', element: <LandingPage /> },
      { path: '/activate', element: <ActivatePage /> },
      { path: '/p/:passportCode', element: <PassportScanPage /> },
      { path: '/c/:claimCode', element: <ClaimPage /> },
      { path: '/i/:inviteToken', element: <InvitePage /> },
      { path: '/r/:code', lazy: page(() => import('@/features/partners/CustomerOffers'), (m) => m.ReferralLanding) },
      { path: '/verify', lazy: page(() => import('@/features/certificates/VerifyPage'), (m) => m.VerifyPage) },
      { path: '/verify/:verifyCode', lazy: page(() => import('@/features/certificates/VerifyPage'), (m) => m.VerifyPage) },
      { path: '/login', element: <LoginPage /> },
      { path: '/signup', element: <SignupPage /> },
      { path: '/forgot-password', element: <ForgotPasswordPage /> },
      { path: '/reset-password', element: <ResetPasswordPage /> },
      { path: '/choose', element: <ChooseWorkspacePage /> },
      // Spec 12 mục 7b: sau lần đăng nhập đầu — họ tên, năm sinh, loại tài khoản, sinh mã VNC
      { path: '/welcome', element: <WelcomePage /> },
      // Spec 34: đăng nhập không cần nhớ mã VNC
      { path: '/vao/:token', lazy: page(() => import('@/pages/auth/VaoPage'), (m) => m.VaoPage) },
      { path: '/sso', lazy: page(() => import('@/pages/auth/SsoPage'), (m) => m.SsoPage) },
      // Spec 40: nối app VN Centre Golf Simulator với mã VNC (tự kiểm tra đăng nhập)
      { path: '/noi-game', lazy: page(() => import('@/features/game/GameLinkPage'), (m) => m.GameLinkPage) },
      { path: '/noi-game/buoi-tap/:studentId', lazy: page(() => import('@/features/game/RangeHistoryPage'), (m) => m.RangeHistoryPage) },
      { path: '/claim-children', lazy: page(() => import('@/features/findchild/ClaimChildrenPage'), (m) => m.ClaimChildrenPage) },
      // Spec 12 mục 5–6: Mã VNC của tôi (mọi tài khoản đăng nhập)
      { path: '/vnc', lazy: page(() => import('@/features/vnc/VncPage'), (m) => m.VncPage) },
      { path: '/account', element: <AccountPage /> },
      // Hồ sơ nhân sự (11-module-ho-so-nhan-su): mọi tài khoản đăng nhập, không phụ thuộc không gian
      { path: '/staff', lazy: page(() => import('@/features/staff/StaffProfilePage'), (m) => m.StaffProfilePage) },
      { path: '/staff/u/:userId', lazy: page(() => import('@/features/staff/StaffProfilePage'), (m) => m.StaffProfilePage) },
      { path: '/staff/manage', lazy: page(() => import('@/features/staff/StaffRecordPanel'), (m) => m.StaffScopesPage) },
      { path: '/staff/manage/:kind/:id', lazy: page(() => import('@/features/staff/StaffRecordPanel'), (m) => m.StaffScopePage) },
      { path: '/terms', element: <LegalPage titleKey="pages.terms" /> },
      { path: '/privacy', element: <LegalPage titleKey="pages.privacy" /> },
      { path: '/status', element: <StatusPage /> },
      // Spec 27: người dùng góp thông tin sân tập (tapgolf.vncentre.net) — tự kiểm tra đăng nhập
      { path: '/venues/new', lazy: page(() => import('@/features/venues/contribute/ContributePages'), (m) => m.NewVenuePage) },
      { path: '/venues/mine', lazy: page(() => import('@/features/venues/contribute/ContributePages'), (m) => m.MinePage) },
      { path: '/venues/:id/suggest', lazy: page(() => import('@/features/venues/contribute/ContributePages'), (m) => m.SuggestPage) },
      { path: '/venues/:id/photos', lazy: page(() => import('@/features/venues/contribute/ContributePages'), (m) => m.PhotosPage) },
      { path: '/venues/survey', lazy: page(() => import('@/features/venues/survey/SurveyPages'), (m) => m.SurveyorPage) },
      { path: '/venues/survey/:sid', lazy: page(() => import('@/features/venues/survey/SurveyPages'), (m) => m.SurveyFormPage) },
      { path: '/venues/:id/review', lazy: page(() => import('@/features/venues/survey/SurveyPages'), (m) => m.ReviewWritePage) },
      { path: '/venues/:id/claim', lazy: page(() => import('@/features/venues/contribute/ContributePages'), (m) => m.ClaimPage) },
      { path: '*', element: <NotFoundPage /> },
    ],
  },
  workspaceRoute('parent', '/app', PARENT_NAV, [
    { index: true, lazy: page(() => import('@/features/parent/ParentHomePage'), (m) => m.ParentHomePage) },
    { path: 'orders/:orderId', lazy: page(() => import('@/features/orders/OrderPage'), (m) => m.OrderPage) },
    { path: 'find', lazy: page(() => import('@/features/findchild/FindChildPage'), (m) => m.FindChildPage) },
    { path: 'find-phone', lazy: page(() => import('@/features/findchild/FindByPhonePage'), (m) => m.FindByPhonePage) },
    { path: 'children/:studentId', lazy: page(() => import('@/features/profile/ProfilePages'), (m) => m.ParentChildPage) },
    { path: 'children/:studentId/gifts', lazy: page(() => import('@/features/rewards/GiftPages'), (m) => m.GiftShopPage) },
    { path: 'notifications', lazy: page(() => import('@/features/profile/ProfilePages'), (m) => m.NotificationsPage) },
    { path: 'partners', lazy: page(() => import('@/features/partners/CustomerOffers'), (m) => m.PartnerOffersPage) },
    { path: 'peers/:studentId', lazy: page(() => import('@/features/peers/PeersPage'), (m) => m.ParentPeersPage) },
    { path: 'scholarship/:studentId', lazy: page(() => import('@/features/compete/ScholarshipPage'), (m) => m.ParentScholarshipPage) },
    { path: 'compete/:studentId', lazy: page(() => import('@/features/compete/CompetePage'), (m) => m.ParentCompetePage) },
    { path: 'analysis/:studentId', lazy: page(() => import('@/features/sg/SgPage'), (m) => m.ParentSgPage) },
    { path: 'training', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingHomePage) },
    { path: 'training/goal', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingGoalPage) },
    { path: 'training/test', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingTestPage) },
    { path: 'training/session', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingSessionPage) },
    { path: 'training/plan', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingPlanPage) },
    { path: 'training/rounds', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingRoundsPage) },
    { path: 'training/clubs', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingClubsPage) },
    // Spec 25: thẻ thử thách và bài kiểm tra luật của người lớn
    { path: 'training/challenges', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingChallengesPage) },
    { path: 'training/c/:challengeId', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingChallengePage) },
    { path: 'training/quiz/:code', lazy: page(() => import('@/features/training/TrainingPages'), (m) => m.TrainingQuizPage) },
    // Spec 24: tập luyện của các con, thẻ thử thách, thư viện bài tập
    { path: 'training/kid/:studentId', lazy: page(() => import('@/features/training/JuniorTraining'), (m) => m.ParentKidTrainingPage) },
    { path: 'training/kid/:studentId/c/:challengeId', lazy: page(() => import('@/features/training/JuniorTraining'), (m) => m.ParentKidChallengePage) },
    { path: 'training/library', lazy: page(() => import('@/features/training/JuniorTraining'), (m) => m.ParentLibraryPage) },
    { path: 'training/kid/:studentId/path', lazy: page(() => import('@/features/training/JuniorPath'), (m) => m.ParentKidPathPage) },
    { path: 'training/kid/:studentId/keep', lazy: page(() => import('@/features/training/KeepForm'), (m) => m.ParentKidKeepPage) },
    { path: 'training/kid/:studentId/boost', lazy: page(() => import('@/features/training/BoostForm'), (m) => m.ParentKidBoostPage) },
    { path: '*', element: <ComingSoon /> },
  ]),
  workspaceRoute('event', '/event', EVENT_NAV, [
    { index: true, lazy: page(() => import('@/features/events/CounterPages'), (m) => m.EventStaffHome) },
    { path: ':eventId', lazy: page(() => import('@/features/events/CounterPages'), (m) => m.CounterPage) },
    { path: ':eventId/crew', lazy: page(() => import('@/features/events/CrewBoard'), (m) => m.CrewBoardPage) },
  ]),
  workspaceRoute('league', '/league', LEAGUE_NAV, [
    { index: true, lazy: page(() => import('@/features/league/LeagueStaffPages'), (m) => m.LeagueStaffHome) },
    { path: 'scan', lazy: page(() => import('@/features/league/LeagueStaffPages'), (m) => m.LeagueStaffScanPage) },
    { path: 'students/:studentId', lazy: page(() => import('@/features/league/LeagueStaffPages'), (m) => m.LeagueStaffStudentPage) },
    { path: '*', element: <NotFoundPage /> },
  ]),
  workspaceRoute('partner', '/partner', PARTNER_NAV, [
    { index: true, lazy: page(() => import('@/features/partners/CounterPages'), (m) => m.PartnerCounterHome) },
    { path: 'venues', lazy: page(() => import('@/features/venues/contribute/OwnerPage'), (m) => m.OwnerVenuesPage) },
    { path: '*', element: <NotFoundPage /> },
  ]),
  workspaceRoute('student', '/me', STUDENT_NAV, [
    { index: true, lazy: page(() => import('@/features/profile/ProfilePages'), (m) => m.StudentMePage) },
    { path: 'peers', lazy: page(() => import('@/features/peers/PeersPage'), (m) => m.StudentPeersPage) },
    { path: 'scholarship', lazy: page(() => import('@/features/compete/ScholarshipPage'), (m) => m.StudentScholarshipPage) },
    { path: 'compete', lazy: page(() => import('@/features/compete/CompetePage'), (m) => m.StudentCompetePage) },
    { path: 'analysis', lazy: page(() => import('@/features/sg/SgPage'), (m) => m.StudentSgPage) },
    { path: 'training', lazy: page(() => import('@/features/training/JuniorTraining'), (m) => m.StudentTrainingPage) },
    { path: 'training/c/:challengeId', lazy: page(() => import('@/features/training/JuniorTraining'), (m) => m.StudentChallengePage) },
    { path: 'training/library', lazy: page(() => import('@/features/training/JuniorTraining'), (m) => m.StudentLibraryPage) },
    { path: 'training/path', lazy: page(() => import('@/features/training/JuniorPath'), (m) => m.StudentPathPage) },
    { path: 'training/keep', lazy: page(() => import('@/features/training/KeepForm'), (m) => m.StudentKeepPage) },
    { path: 'training/boost', lazy: page(() => import('@/features/training/BoostForm'), (m) => m.StudentBoostPage) },
    { path: '*', element: <NotFoundPage /> },
  ]),
  // Lớp học trực tiếp: toàn màn hình, không menu, không logo (dùng được trong trường Vinschool)
  {
    path: '/coach/live/:classId',
    element: (
      <RequireWorkspace workspace="coach">
        <Outlet />
      </RequireWorkspace>
    ),
    hydrateFallbackElement: <FullPageSpinner />,
    children: [
      { index: true, lazy: page(() => import('@/features/coach/live/LiveClassPage'), (m) => m.LiveClassPage) },
      // Việc 4: trình chiếu bảng điểm cho các con
      { path: 'show', lazy: page(() => import('@/features/coach/live/ShowPage'), (m) => m.ShowPage) },
    ],
  },
  workspaceRoute('coach', '/coach', COACH_NAV, [
    { index: true, lazy: page(() => import('@/features/coach/CoachPages'), (m) => m.CoachHomePage) },
    { path: 'classes/:classId', lazy: page(() => import('@/features/coach/CoachPages'), (m) => m.CoachClassPage) },
    { path: 'classes/:classId/game', lazy: page(() => import('@/features/game/GameClassPage'), (m) => m.GameClassPage) },
    { path: 'classes/:classId/training', lazy: page(() => import('@/features/training/JuniorTraining'), (m) => m.CoachClassTrainingPage) },
    { path: 'students/:studentId', lazy: page(() => import('@/features/profile/ProfilePages'), (m) => m.CoachStudentPage) },
    { path: 'scan', lazy: page(() => import('@/features/profile/ProfilePages'), (m) => m.CoachScanPage) },
    // Tập luyện của từng học viên cho HLV: Giữ phong độ, Tăng tốc, Lộ trình, duyệt giờ (29/11/2026)
    { path: 'students/:studentId/training', lazy: page(() => import('@/features/training/CoachStudentTraining'), (m) => m.CoachStudentTrainingPage) },
    { path: 'students/:studentId/training/keep', lazy: page(() => import('@/features/training/CoachStudentTraining'), (m) => m.CoachStudentKeepPage) },
    { path: 'students/:studentId/training/boost', lazy: page(() => import('@/features/training/CoachStudentTraining'), (m) => m.CoachStudentBoostPage) },
    { path: 'students/:studentId/training/path', lazy: page(() => import('@/features/training/CoachStudentTraining'), (m) => m.CoachStudentPathPage) },
    { path: 'students/:studentId/training/c/:challengeId', lazy: page(() => import('@/features/training/CoachStudentTraining'), (m) => m.CoachStudentChallengePage) },
    { path: 'rewards', lazy: page(() => import('@/features/rewards/RewardRecordPage'), (m) => m.CoachRewardsPage) },
    { path: 'queue', lazy: page(() => import('@/features/review/ReviewQueuePage'), (m) => m.ReviewQueuePage) },
    { path: 'history', lazy: page(() => import('@/features/school/SchoolPages'), (m) => m.CenterHistoryImportPage) },
    { path: 'certificates', lazy: page(() => import('@/features/certificates/CertificatesPage'), (m) => m.CertificatesPage) },
    { path: '*', element: <NotFoundPage /> },
  ]),
  workspaceRoute('school', '/school', SCHOOL_NAV, [
    { index: true, lazy: page(() => import('@/features/school/SchoolPages'), (m) => m.SchoolHomePage) },
    { path: 'students', lazy: page(() => import('@/features/school/SchoolPages'), (m) => m.SchoolStudentsPage) },
    { path: 'students/:studentId', lazy: page(() => import('@/features/school/SchoolPages'), (m) => m.SchoolStudentPage) },
    { path: 'grades', lazy: page(() => import('@/features/school/SchoolPages'), (m) => m.SchoolGradesPage) },
    { path: 'history', lazy: page(() => import('@/features/school/SchoolPages'), (m) => m.SchoolHistoryPage) },
    { path: '*', element: <NotFoundPage /> },
  ]),
  workspaceRoute('admin', '/admin', ADMIN_NAV, [
    { index: true, lazy: page(() => import('@/features/admin/AdminHomePage'), (m) => m.AdminHomePage) },
    ...ADMIN_NAV.filter((n) => n.to !== '/admin').map<RouteObject>((n) => ({
      path: n.to.replace('/admin/', ''),
      ...(n.lazy ? { lazy: n.lazy } : { element: <ComingSoon /> }),
    })),
    { path: 'students/:studentId', lazy: page(() => import('@/features/admin/StudentDetailPage'), (m) => m.StudentDetailPage) },
    { path: 'classes/:classId', lazy: page(() => import('@/features/admin/ClassDetailPage'), (m) => m.ClassDetailPage) },
    { path: 'events/:eventId', lazy: page(() => import('@/features/events/EventsAdmin'), (m) => m.EventDetailPage) },
    // Khu quản trị sân (docs/plan/khu-quan-tri-san.md): màn 2–4 làm ở B2; Cảm nhận, Quanh sân (B3), Đăng (B4) tạm hiện "Sắp ra mắt"
    { path: 'courses/new', lazy: page(() => import('@/features/courses/NewCoursePage'), (m) => m.NewCoursePage) },
    {
      path: 'courses/:id',
      lazy: page(() => import('@/features/courses/CourseShell'), (m) => m.CourseShell),
      children: [
        { index: true, lazy: page(() => import('@/features/courses/CourseShell'), (m) => m.CourseIndexRedirect) },
        { path: 'info', lazy: page(() => import('@/features/courses/CourseInfoPage'), (m) => m.CourseInfoPage) },
        { path: 'photos', lazy: page(() => import('@/features/courses/CoursePhotosPage'), (m) => m.CoursePhotosPage) },
        { path: 'review', element: <ComingSoon /> },
        { path: 'places', element: <ComingSoon /> },
        { path: 'publish', element: <ComingSoon /> },
      ],
    },
    // Spec 26: brands, import trước :id để không bị hiểu là mã địa điểm
    { path: 'venues/brands', lazy: page(() => import('@/features/venues/BrandsPage'), (m) => m.BrandsPage) },
    { path: 'venues/queue', lazy: page(() => import('@/features/venues/contribute/ReviewPages'), (m) => m.QueuePage) },
    { path: 'venues/photos', lazy: page(() => import('@/features/venues/contribute/ReviewPages'), (m) => m.PhotoQueuePage) },
    { path: 'venues/surveys', lazy: page(() => import('@/features/venues/survey/AdminSurveyPages'), (m) => m.AdminSurveysPage) },
    { path: 'venues/reviews', lazy: page(() => import('@/features/venues/survey/AdminSurveyPages'), (m) => m.AdminReviewsPage) },
    { path: 'venues/import', lazy: page(() => import('@/features/venues/ImportPage'), (m) => m.ImportPage) },
    { path: 'venues/:id', lazy: page(() => import('@/features/venues/VenueEditPage'), (m) => m.VenueEditPage) },
    { path: 'passports/:batchId', lazy: page(() => import('@/features/passports/BatchDetailPage'), (m) => m.BatchDetailPage) },
    { path: '*', element: <NotFoundPage /> },
  ]),
])
