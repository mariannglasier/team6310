import { Link } from 'react-router'
import { externalLinks } from '../../app/externalLinks'
import { paths } from '../../app/paths'
import { PageSection } from '../../components/ui/PageSection'

export function SourcesPage() {
  return (
    <PageSection title="Sources">
      <p>
        The CAC Poverty Exercise uses fictional households and scenarios
        informed by economic data and Community Assistance Center program
        information. Simulated wages, expenses, and balances reflect the
        exercise’s household assumptions.
      </p>

      <h2>Wages, prices, and rent</h2>
      <ul>
        <li>
          <a href="https://www.bls.gov/oes/">U.S. Bureau of Labor Statistics</a>{' '}
          provides occupational wage estimates for the Atlanta metro area. Its{' '}
          <a href="https://www.bls.gov/cpi/">Consumer Price Index</a> helps
          update selected costs for inflation.
        </li>
        <li>
          <a href="https://www.eia.gov/electricity/data.php">
            U.S. Energy Information Administration
          </a>{' '}
          provides Georgia residential electricity prices used to estimate
          electricity costs.
        </li>
        <li>
          <a href="https://www.rentcast.io/">RentCast</a> provides market rent
          estimates for six ZIP codes used to calculate a weighted local rent
          estimate.
        </li>
      </ul>

      <h2>Community statistics and services</h2>
      <p>
        <Link to={paths.data}>Explore Data</Link> includes figures from the{' '}
        <a href="https://www.census.gov/programs-surveys/acs/">
          U.S. Census Bureau’s American Community Survey
        </a>
        , <a href="https://fred.stlouisfed.org/">FRED</a>, the U.S. Energy
        Information Administration, and{' '}
        <a href="https://sharefulton.fultoncountyga.gov/">
          Fulton County open data
        </a>
        . Each published figure shows its geography and reporting period. Open
        “About this number” for its source and any calculation notes.
      </p>
      <p>
        <a href={externalLinks.learn}>Community Assistance Center</a> provides
        local program information used in the exercise. Visit CAC’s website for
        current services and eligibility information.
      </p>
    </PageSection>
  )
}

export function PrivacyPage() {
  return (
    <PageSection title="Privacy">
      <h2>What the exercise saves</h2>
      <p>
        You can play, host, or join a group without entering your name, email
        address, or real household finances. The exercise saves your choices,
        fictional household and support settings, simulated balance, and
        progress under a session ID. It also saves your group membership when
        you join a group.
      </p>
      <p>
        The exercise uses Supabase to store gameplay and manage sessions. Your
        browser keeps the session so you can resume in the same browser.
        Clearing site data or switching browsers may remove your access to a
        saved run.
      </p>

      <h2>What hosts and other players see</h2>
      <p>
        Group hosts can see generated participant labels, fictional household
        selections, and readiness in the lobby. The group sees vote totals and
        the shared household’s progress. Other players cannot browse your
        individual playthrough.
      </p>
      <p>
        When the exercise compares decisions across playthroughs, it shows
        combined response counts or percentages. A person who plays more than
        once can contribute more than one run.
      </p>

      <h2>Staff sign-in and donations</h2>
      <p>
        CAC staff use a work email address and password for staff access.
        Donations are handled on CAC’s website. The exercise does not collect
        payment details.
      </p>

      <h2>Privacy questions</h2>
      <p>
        For questions about saved data, retention, or deletion, email the
        Community Assistance Center at{' '}
        <a href="mailto:info@ourcac.org">info@ourcac.org</a>.
      </p>
    </PageSection>
  )
}
