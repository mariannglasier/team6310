import empowermentLogo from '../../assets/cac-empowerment-center.png'
import { cacPreparationDescription } from '../../lib/gameplayText'
import './employment.css'

export function EmpowermentCenterDescription() {
  return (
    <div className="empowerment-center-description">
      <img src={empowermentLogo} alt="" width="382" height="355" />
      <p>{cacPreparationDescription}</p>
    </div>
  )
}
