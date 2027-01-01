import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import StripeReviewList from './StripeReviewList';
import type { StripePendingCharge, StripeReviewFlag } from '../types';

const flag: StripeReviewFlag = {
  id: 7,
  record_type: 'Donor',
  record_id: 20,
  record_name: 'Jane New',
  record_email: 'jane@example.com',
  reason: 'New donor from Stripe',
  created_at: '2027-01-02T00:00:00Z',
};

const charge: StripePendingCharge = {
  id: 3,
  stripe_charge_id: 'ch_1',
  donor_name: 'Chris Payer',
  donor_email: 'chris@example.com',
  amount: 20000,
  charge_date: '2027-01-18',
  description: null,
  reason: 'Plan names more than one child (Sarud, Saran)',
};

const renderList = (props = {}) =>
  render(
    <StripeReviewList
      flags={[flag]}
      pendingCharges={[charge]}
      error={null}
      onLooksGood={jest.fn()}
      {...props}
    />
  );

describe('StripeReviewList', () => {
  it('shows a new record by name', () => {
    renderList();
    expect(screen.getByText('Jane New')).toBeInTheDocument();
  });

  it('shows why a record was flagged', () => {
    renderList();
    expect(screen.getByText('New donor from Stripe')).toBeInTheDocument();
  });

  it('labels whether the record is a donor or a child', () => {
    renderList({ flags: [{ ...flag, record_type: 'Child' }] });
    expect(screen.getByText('New child')).toBeInTheDocument();
  });

  it('passes the flag ID when Looks good is clicked', async () => {
    const onLooksGood = jest.fn();
    renderList({ onLooksGood });
    await userEvent.click(
      screen.getByRole('button', { name: 'Looks good: Jane New' })
    );
    expect(onLooksGood).toHaveBeenCalledWith(7);
  });

  it('shows the amount of a charge that was not imported', () => {
    renderList();
    expect(screen.getByText('$200.00')).toBeInTheDocument();
  });

  it('shows why a charge was not imported', () => {
    renderList();
    expect(
      screen.getByText('Plan names more than one child (Sarud, Saran)')
    ).toBeInTheDocument();
  });

  it('shows nothing when there is nothing to check', () => {
    const { container } = renderList({ flags: [], pendingCharges: [] });
    expect(container).toBeEmptyDOMElement();
  });

  it('shows an error when the items could not be loaded', () => {
    renderList({ flags: [], pendingCharges: [], error: 'Failed to load' });
    expect(screen.getByRole('alert')).toHaveTextContent('Failed to load');
  });
});
