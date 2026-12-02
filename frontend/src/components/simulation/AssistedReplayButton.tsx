import { useState, type ReactNode } from 'react'
import pantryPhoto from '../../assets/foodpantry2.png'
import {
  ExplorerIcon,
  type IconKind,
} from '../../pages/public/data/ExplorerIcon'
import { Button } from '../ui/Button'
import { Dialog } from '../ui/Dialog'
import './assistedReplay.css'

const services: { icon: IconKind; title: string; description: string }[] = [
  {
    icon: 'food',
    title: 'Food support',
    description:
      'Clients receive a weekly food allotment from the CAC Mini-Market. Larger households receive more pounds of food. Families can use SNAP or their own money for the rest of their groceries. Pantry visits can free up money for rent, utilities, and other expenses.',
  },
  {
    icon: 'clothing',
    title: 'Clothing and home goods',
    description:
      'Clients receive a one-time $30 Canopy Thrift credit per household member and have six months to use it on clothing, shoes, or household goods. Shopping on sale days can make the credit go further.',
  },
  {
    icon: 'housing',
    title: 'Bill assistance',
    description:
      'Eligible clients can receive emergency help with a portion of their rent, mortgage, or utility bills.',
  },
  {
    icon: 'employment',
    title: 'Empowerment Center',
    description:
      'Clients can access adult education, career services, job training, and skill-building opportunities through the Empowerment Center.',
  },
  {
    icon: 'finances',
    title: 'Tax filing help',
    description:
      'Clients can get help preparing and filing their tax returns and identifying tax credits they may qualify for.',
  },
  {
    icon: 'youth',
    title: 'Children’s programs',
    description:
      'Children in eligible families can receive seasonal support such as school supplies and winter coats.',
  },
]

export function AssistedReplayButton({
  children,
  disabled,
  onContinue,
}: {
  children: ReactNode
  disabled?: boolean
  onContinue: () => void
}) {
  const [open, setOpen] = useState(false)

  return (
    <>
      <Button disabled={disabled} onClick={() => setOpen(true)}>
        {children}
      </Button>
      {open && (
        <Dialog
          open
          focusTitle
          className="assisted-replay"
          title="You’re approved for CAC assistance"
          description="After requesting help, you went to your CAC enrollment appointment with photo ID, proof of address and income, and records for any children in your household. CAC reviewed your documents and approved your enrollment."
          headerAside={
            <img className="assisted-replay__photo" src={pantryPhoto} alt="" />
          }
          dismissLabel="Back to results"
          onDismiss={() => setOpen(false)}
          content={
            <div className="assisted-replay__content">
              <h3>How CAC supports clients</h3>
              <ul className="assisted-replay__services">
                {services.map(({ icon, title, description }) => (
                  <li key={icon}>
                    <span className="assisted-replay__icon">
                      <ExplorerIcon kind={icon} />
                    </span>
                    <div>
                      <h4>{title}</h4>
                      <p>{description}</p>
                    </div>
                  </li>
                ))}
              </ul>
            </div>
          }
        >
          <Button
            onClick={() => {
              setOpen(false)
              onContinue()
            }}
          >
            Continue to assisted replay
          </Button>
        </Dialog>
      )}
    </>
  )
}
