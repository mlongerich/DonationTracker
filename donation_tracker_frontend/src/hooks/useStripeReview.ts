import { useState, useCallback } from 'react';
import apiClient from '../api/client';
import { StripePendingCharge, StripeReviewFlag } from '../types';

export interface UseStripeReviewReturn {
  flags: StripeReviewFlag[];
  pendingCharges: StripePendingCharge[];
  count: number;
  error: string | null;
  fetchStripeReview: () => Promise<void>;
  clearFlag: (id: number) => Promise<void>;
}

export const useStripeReview = (): UseStripeReviewReturn => {
  const [flags, setFlags] = useState<StripeReviewFlag[]>([]);
  const [pendingCharges, setPendingCharges] = useState<StripePendingCharge[]>(
    []
  );
  const [error, setError] = useState<string | null>(null);

  const fetchStripeReview = useCallback(async () => {
    setError(null);
    try {
      const [flagsResponse, chargesResponse] = await Promise.all([
        apiClient.get('/api/stripe_review_flags'),
        apiClient.get('/api/admin/stripe_pending_charges'),
      ]);
      setFlags(flagsResponse.data.stripe_review_flags);
      setPendingCharges(chargesResponse.data.stripe_pending_charges);
    } catch (err: any) {
      setError(
        err.response?.data?.error || 'Failed to fetch Stripe review items'
      );
    }
  }, []);

  const clearFlag = useCallback(async (id: number) => {
    setError(null);
    try {
      await apiClient.delete(`/api/stripe_review_flags/${id}`);
      setFlags((current) => current.filter((flag) => flag.id !== id));
    } catch (err: any) {
      setError(err.response?.data?.error || 'Failed to clear the flag');
    }
  }, []);

  return {
    flags,
    pendingCharges,
    count: flags.length + pendingCharges.length,
    error,
    fetchStripeReview,
    clearFlag,
  };
};
