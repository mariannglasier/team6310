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

      <h2>Simulation wages, bills, and prices</h2>
      <ul>
        <li>
          <a href="https://www.bls.gov/oes/">U.S. Bureau of Labor Statistics</a>{' '}
          Occupational Employment and Wage Statistics provide Atlanta-metro
          occupational wage estimates used for job pay in the exercise. Its{' '}
          <a href="https://www.bls.gov/cpi/">Consumer Price Index</a> updates
          scenario prices, fees, interview clothing, and household tax credits
          for inflation.
        </li>
        <li>
          <a href="https://www.eia.gov/electricity/data.php">
            U.S. Energy Information Administration
          </a>{' '}
          provides Georgia residential electricity prices used to estimate
          electricity bills.
        </li>
        <li>
          <a href="https://www.rentcast.io/">RentCast</a> provides market rent
          estimates for six ZIP codes used to calculate a weighted local rent
          estimate.
        </li>
      </ul>

      <h2>Simulation community and CAC facts</h2>
      <ul>
        <li>
          The{' '}
          <a href="https://www.census.gov/programs-surveys/acs/">
            U.S. Census Bureau’s American Community Survey
          </a>{' '}
          supplies local community measures shown with scenario decisions.
        </li>
        <li>
          The same BLS Consumer Price Index and Energy Information
          Administration series can also supply priced or electricity-related
          facts on scenario results.
        </li>
        <li>
          <a href={externalLinks.learn}>Community Assistance Center</a> program
          records inform CAC impact facts shown when CAC support is available in
          a run.
        </li>
      </ul>

      <h2>Explore Data</h2>
      <p>
        <Link to={paths.data}>Explore Data</Link> includes figures from the{' '}
        <a href="https://www.census.gov/programs-surveys/acs/">
          U.S. Census Bureau’s American Community Survey
        </a>{' '}
        and{' '}
        <a href="https://www.census.gov/programs-surveys/saipe/">
          Small Area Income and Poverty Estimates
        </a>
        , the{' '}
        <a href="https://www.bls.gov/cpi/">
          Bureau of Labor Statistics Consumer Price Index
        </a>
        , <a href="https://fred.stlouisfed.org/">FRED</a>, the U.S. Energy
        Information Administration,{' '}
        <a href="https://sharefulton.fultoncountyga.gov/">
          Fulton County open data
        </a>
        , and Community Assistance Center program outcomes. Each published
        figure shows its geography and reporting period. Open “About this
        number” for its source and any calculation notes.
      </p>

      <h2>Additional catalog sources</h2>
      <p>
        The project catalog also includes these reference sources for housing,
        food, financial capability, and eviction context:
      </p>
      <ul>
        <li>
          <a href="https://www.huduser.gov/portal/datasets/fmr/smallarea/index.html">
            HUD Fair Market Rents
          </a>{' '}
          and{' '}
          <a href="https://www.huduser.gov/portal/datasets/il.html">
            HUD Income Limits
          </a>{' '}
          for regional rent benchmarks and housing-assistance income
          thresholds.
        </li>
        <li>
          <a href="https://www.fns.usda.gov/research/cnpp/usda-food-plans/cost-food-monthly-reports">
            USDA Food Plans
          </a>{' '}
          monthly cost-of-food reports for household food-budget reference
          amounts.
        </li>
        <li>
          <a href="https://evictionlab.org/eviction-tracking/get-the-data/">
            Eviction Lab
          </a>{' '}
          Eviction Tracking System data files for eviction-related community
          context.
        </li>
        <li>
          <a href="https://www.finrafoundation.org/nfcs-data-and-downloads">
            FINRA National Financial Capability Study
          </a>{' '}
          for survey measures of emergency savings and household financial
          resilience.
        </li>
      </ul>
      <p>
        Visit CAC’s website for current services and eligibility information.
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
