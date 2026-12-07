import { Navigate, Route, Routes } from 'react-router'
import { AppLayout } from '../layouts/AppLayout'
import { AdminLoginPage } from '../pages/admin/AdminPages'
import { AdminDashboardPage } from '../pages/admin/dashboard/AdminDashboardPage'
import { HostPage, JoinPage } from '../pages/group/GroupPages'
import { SimulationPage } from '../pages/individual/SimulationPage'
import { ReviewPage } from '../pages/individual/ReviewPage'
import {
  IndividualPage,
  ResultsPage,
} from '../pages/individual/SimulationPages'
import { SetupProvider } from '../state/SetupProvider'
import { StaffAuthProvider } from '../state/StaffAuthProvider'
import {
  DonatePage,
  LearnPage,
  NotFoundPage,
} from '../pages/public/InformationPages'
import { PrivacyPage, SourcesPage } from '../pages/public/ResourcePages'
import { LandingPage } from '../pages/public/LandingPage'
import { DataExplorerPage } from '../pages/public/data/DataExplorerPage'
import { IntegrationTestPage } from '../pages/development/IntegrationTestPage'
import { AdminRouteBoundary } from './AdminRouteBoundary'
import { paths } from './paths'

export function AppRoutes() {
  return (
    <SetupProvider>
      <Routes>
        <Route element={<AppLayout />}>
          {import.meta.env.DEV && (
            <Route
              path="/dev/integration-test"
              element={<IntegrationTestPage />}
            />
          )}
          <Route path={paths.home} element={<LandingPage />} />
          <Route path={paths.learn} element={<LearnPage />} />
          <Route path={paths.donate} element={<DonatePage />} />
          <Route path={paths.data} element={<DataExplorerPage />} />
          <Route path={paths.privacy} element={<PrivacyPage />} />
          <Route path={paths.sources} element={<SourcesPage />} />
          <Route
            path={paths.introduction}
            element={<Navigate to={paths.individual} replace />}
          />
          <Route path={paths.individual} element={<IndividualPage />} />
          <Route path={paths.review} element={<ReviewPage />} />
          <Route path={paths.simulation} element={<SimulationPage />} />
          <Route path={paths.results} element={<ResultsPage />} />
          <Route path={paths.host} element={<HostPage />} />
          <Route path={paths.join} element={<JoinPage />} />
          <Route element={<StaffAuthProvider />}>
            <Route path={paths.adminLogin} element={<AdminLoginPage />} />
            <Route element={<AdminRouteBoundary />}>
              <Route
                path={paths.adminDashboard}
                element={<AdminDashboardPage />}
              />
            </Route>
          </Route>
          <Route path="*" element={<NotFoundPage />} />
        </Route>
      </Routes>
    </SetupProvider>
  )
}
