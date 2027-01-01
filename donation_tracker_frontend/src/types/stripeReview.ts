/**
 * A donor or child the Stripe import created, waiting for an admin to check it.
 */
export interface StripeReviewFlag {
  id: number;
  record_type: 'Donor' | 'Child';
  record_id: number;
  record_name: string;
  record_email: string | null;
  reason: string;
  created_at: string;
}

/**
 * A Stripe charge that was not imported because the rules could not settle it.
 */
export interface StripePendingCharge {
  id: number;
  stripe_charge_id: string;
  donor_name: string | null;
  donor_email: string | null;
  amount: number; // cents
  charge_date: string;
  description: string | null;
  reason: string;
}
