import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import SponsorshipList from './SponsorshipList';
import { Sponsorship } from '../types';

const defaultProps = {
  onDelete: jest.fn(),
  onEnd: jest.fn(),
  onReactivate: jest.fn(),
  onEdit: jest.fn(),
};

const activeSponsorshipWithDonations: Sponsorship = {
  id: 1,
  donor_id: 1,
  donor_name: 'John Doe',
  child_id: 1,
  child_name: 'Maria',
  project_id: 1,
  project_title: 'Sponsor Maria',
  monthly_amount: '5000',
  start_date: '2025-01-01',
  active: true,
  donations_count: 2,
};

const activeSponsorshipNoDonations: Sponsorship = {
  ...activeSponsorshipWithDonations,
  id: 2,
  donations_count: 0,
};

const endedSponsorship: Sponsorship = {
  id: 3,
  donor_id: 2,
  donor_name: 'Jane Smith',
  child_id: 2,
  child_name: 'Juan',
  project_id: 2,
  project_title: 'Sponsor Juan',
  monthly_amount: '3000',
  start_date: '2025-01-01',
  end_date: '2025-06-01',
  active: false,
  donations_count: 5,
};

describe('SponsorshipList', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('renders table with sponsorship data', () => {
    render(
      <SponsorshipList
        sponsorships={[activeSponsorshipWithDonations]}
        {...defaultProps}
      />
    );

    expect(screen.getByText('John Doe')).toBeInTheDocument();
    expect(screen.getByText('Maria')).toBeInTheDocument();
    expect(screen.getByText(/\$50/)).toBeInTheDocument();
  });

  it('shows empty state when no sponsorships', () => {
    render(<SponsorshipList sponsorships={[]} {...defaultProps} />);

    expect(screen.getByText(/no sponsorships found/i)).toBeInTheDocument();
  });

  it('shows End button for active sponsorship with donations', () => {
    render(
      <SponsorshipList
        sponsorships={[activeSponsorshipWithDonations]}
        {...defaultProps}
      />
    );

    expect(screen.getByRole('button', { name: /end/i })).toBeInTheDocument();
    expect(
      screen.queryByRole('button', { name: /delete/i })
    ).not.toBeInTheDocument();
    expect(
      screen.queryByRole('button', { name: /reactivate/i })
    ).not.toBeInTheDocument();
  });

  it('shows Delete button for active sponsorship with no donations', () => {
    render(
      <SponsorshipList
        sponsorships={[activeSponsorshipNoDonations]}
        {...defaultProps}
      />
    );

    expect(screen.getByRole('button', { name: /delete/i })).toBeInTheDocument();
    expect(
      screen.queryByRole('button', { name: /end/i })
    ).not.toBeInTheDocument();
    expect(
      screen.queryByRole('button', { name: /reactivate/i })
    ).not.toBeInTheDocument();
  });

  it('shows Reactivate button for ended sponsorship', () => {
    render(
      <SponsorshipList sponsorships={[endedSponsorship]} {...defaultProps} />
    );

    expect(
      screen.getByRole('button', { name: /reactivate/i })
    ).toBeInTheDocument();
    expect(
      screen.queryByRole('button', { name: /end/i })
    ).not.toBeInTheDocument();
    expect(
      screen.queryByRole('button', { name: /delete/i })
    ).not.toBeInTheDocument();
  });

  it('shows Edit button for all sponsorships', () => {
    render(
      <SponsorshipList
        sponsorships={[activeSponsorshipWithDonations, endedSponsorship]}
        {...defaultProps}
      />
    );

    const editButtons = screen.getAllByRole('button', { name: /edit/i });
    expect(editButtons).toHaveLength(2);
  });

  it('calls onEnd when End button is clicked', async () => {
    const user = userEvent.setup();

    render(
      <SponsorshipList
        sponsorships={[activeSponsorshipWithDonations]}
        {...defaultProps}
      />
    );

    await user.click(screen.getByRole('button', { name: /end/i }));
    expect(defaultProps.onEnd).toHaveBeenCalledWith(
      activeSponsorshipWithDonations.id
    );
  });

  it('calls onDelete when Delete button is clicked', async () => {
    const user = userEvent.setup();

    render(
      <SponsorshipList
        sponsorships={[activeSponsorshipNoDonations]}
        {...defaultProps}
      />
    );

    await user.click(screen.getByRole('button', { name: /delete/i }));
    expect(defaultProps.onDelete).toHaveBeenCalledWith(
      activeSponsorshipNoDonations.id
    );
  });

  it('calls onReactivate when Reactivate button is clicked', async () => {
    const user = userEvent.setup();

    render(
      <SponsorshipList sponsorships={[endedSponsorship]} {...defaultProps} />
    );

    await user.click(screen.getByRole('button', { name: /reactivate/i }));
    expect(defaultProps.onReactivate).toHaveBeenCalledWith(endedSponsorship.id);
  });

  it('calls onEdit with sponsorship when Edit button is clicked', async () => {
    const user = userEvent.setup();

    render(
      <SponsorshipList
        sponsorships={[activeSponsorshipWithDonations]}
        {...defaultProps}
      />
    );

    await user.click(screen.getByRole('button', { name: /edit/i }));
    expect(defaultProps.onEdit).toHaveBeenCalledWith(
      activeSponsorshipWithDonations
    );
  });
});
