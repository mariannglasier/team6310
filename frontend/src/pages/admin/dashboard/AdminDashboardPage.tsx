import { useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { useStaffAuth } from '../../../state/staffAuthContext'
import { ScenarioWorkspace } from './ScenarioWorkspace'
import './admin.css'

export function AdminDashboardPage() {
  const { state: auth, signOut } = useStaffAuth()
  const [cmsDirty, setCmsDirty] = useState(false)
  const [signingOut, setSigningOut] = useState(false)

  return (
    <section className="admin" aria-labelledby="page-heading">
      <header className="cms-header">
        <div>
          <h1 id="page-heading" tabIndex={-1}>
            Employee dashboard
          </h1>
          {auth.status === 'staff' && (
            <p>
              Signed in as <strong>{auth.session.email}</strong>
            </p>
          )}
        </div>
        <Button
          variant="secondary"
          disabled={cmsDirty}
          loading={signingOut}
          onClick={() => {
            setSigningOut(true)
            void signOut()
          }}
        >
          Sign Out
        </Button>
      </header>
      <ScenarioWorkspace editions={[]} onDirtyChange={setCmsDirty} />
    </section>
  )
}
