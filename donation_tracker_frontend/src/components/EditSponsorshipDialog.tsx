import { useState, useEffect } from 'react';
import { Button, Stack, TextField, Typography } from '@mui/material';
import { DatePicker } from '@mui/x-date-pickers/DatePicker';
import dayjs, { Dayjs } from 'dayjs';
import StandardDialog from './StandardDialog';
import { Sponsorship } from '../types';
import { formatCurrency, parseCurrency } from '../utils/currency';

interface EditSponsorshipDialogProps {
  open: boolean;
  sponsorship: Sponsorship | null;
  onClose: () => void;
  onConfirm: (data: {
    monthly_amount?: number;
    start_date?: string;
  }) => Promise<void>;
}

const EditSponsorshipDialog: React.FC<EditSponsorshipDialogProps> = ({
  open,
  sponsorship,
  onClose,
  onConfirm,
}) => {
  const [monthlyAmountDollars, setMonthlyAmountDollars] = useState('');
  const [startDate, setStartDate] = useState<Dayjs | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (sponsorship) {
      const dollars = (Number(sponsorship.monthly_amount) / 100).toFixed(2);
      setMonthlyAmountDollars(dollars);
      setStartDate(
        sponsorship.start_date ? dayjs(sponsorship.start_date) : null
      );
    }
  }, [sponsorship]);

  const handleConfirm = async () => {
    try {
      const data: { monthly_amount?: number; start_date?: string } = {
        monthly_amount: parseCurrency(monthlyAmountDollars),
      };
      if (startDate?.isValid()) {
        data.start_date = startDate.format('YYYY-MM-DD');
      }
      await onConfirm(data);
      onClose();
    } catch (err: any) {
      setError(err.response?.data?.error || 'Failed to update sponsorship');
    }
  };

  if (!sponsorship) return null;

  return (
    <StandardDialog
      open={open}
      onClose={onClose}
      title="Edit Sponsorship"
      error={error}
      onErrorClose={() => setError(null)}
      maxWidth="xs"
    >
      <Stack spacing={2}>
        <Typography variant="body2" color="text.secondary">
          Donor: {sponsorship.donor_name}
        </Typography>
        <Typography variant="body2" color="text.secondary">
          Child: {sponsorship.child_name}
        </Typography>
        <TextField
          label="Monthly Amount ($)"
          size="small"
          fullWidth
          value={monthlyAmountDollars}
          onChange={(e) => setMonthlyAmountDollars(e.target.value)}
          type="number"
          inputProps={{ min: 0, step: '0.01' }}
        />
        <DatePicker
          label="Start Date"
          value={startDate}
          onChange={setStartDate}
          slotProps={{ textField: { size: 'small', fullWidth: true } }}
        />
        <Button
          variant="contained"
          color="primary"
          fullWidth
          onClick={handleConfirm}
        >
          Save Changes
        </Button>
      </Stack>
    </StandardDialog>
  );
};

export default EditSponsorshipDialog;
