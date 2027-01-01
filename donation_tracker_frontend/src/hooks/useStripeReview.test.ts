import { renderHook, act } from '@testing-library/react';
import { useStripeReview } from './useStripeReview';
import apiClient from '../api/client';

jest.mock('../api/client');
const mockedApiClient = apiClient as jest.Mocked<typeof apiClient>;

const flag = { id: 7, record_type: 'Donor', record_name: 'New Donor' };
const charge = { id: 3, stripe_charge_id: 'ch_1', amount: 10000 };

const loadHook = async () => {
  const { result } = renderHook(() => useStripeReview());
  await act(async () => {
    await result.current.fetchStripeReview();
  });
  return result;
};

describe('useStripeReview', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockedApiClient.get.mockImplementation((url: string) =>
      Promise.resolve({
        data: url.includes('pending')
          ? { stripe_pending_charges: [charge] }
          : { stripe_review_flags: [flag] },
      })
    );
    mockedApiClient.delete.mockResolvedValue({});
  });

  it('loads flagged records', async () => {
    const result = await loadHook();
    expect(result.current.flags).toEqual([flag]);
  });

  it('loads pending charges', async () => {
    const result = await loadHook();
    expect(result.current.pendingCharges).toEqual([charge]);
  });

  it('counts both for the tab badge', async () => {
    const result = await loadHook();
    expect(result.current.count).toBe(2);
  });

  it('reports an error when loading fails', async () => {
    mockedApiClient.get.mockRejectedValue(new Error('down'));
    const result = await loadHook();
    expect(result.current.error).toBe('Failed to fetch Stripe review items');
  });

  it('removes a flag once the server has cleared it', async () => {
    const result = await loadHook();
    await act(async () => {
      await result.current.clearFlag(7);
    });
    expect(result.current.flags).toEqual([]);
  });

  it('asks the server to clear the flag', async () => {
    const result = await loadHook();
    await act(async () => {
      await result.current.clearFlag(7);
    });
    expect(mockedApiClient.delete).toHaveBeenCalledWith(
      '/api/stripe_review_flags/7'
    );
  });

  it('keeps the flag when clearing fails', async () => {
    mockedApiClient.delete.mockRejectedValue(new Error('down'));
    const result = await loadHook();
    await act(async () => {
      await result.current.clearFlag(7);
    });
    expect(result.current.flags).toEqual([flag]);
  });
});
