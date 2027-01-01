import { useState } from 'react';
import { Button, Stack } from '@mui/material';
import { DatePicker } from '@mui/x-date-pickers/DatePicker';
import dayjs, { Dayjs } from 'dayjs';
import StandardDialog from './StandardDialog';

interface EndSponsorshipDialogProps {
  open: boolean;
  onClose: () => void;
  onConfirm: (endDate: string) => Promise<void>;
}

const EndSponsorshipDialog: React.FC<EndSponsorshipDialogProps> = ({
  open,
  onClose,
  onConfirm,
}) => {
  const [selectedDate, setSelectedDate] = useState<Dayjs | null>(dayjs());
  const [error, setError] = useState<string | null>(null);

  const handleConfirm = async () => {
    if (!selectedDate || !selectedDate.isValid()) return;

    try {
      await onConfirm(selectedDate.format('YYYY-MM-DD'));
      onClose();
    } catch (err: any) {
      setError(err.response?.data?.error || 'Failed to end sponsorship');
    }
  };

  return (
    <StandardDialog
      open={open}
      onClose={onClose}
      title="End Sponsorship"
      error={error}
      onErrorClose={() => setError(null)}
      maxWidth="xs"
    >
      <Stack spacing={2}>
        <DatePicker
          label="End Date"
          value={selectedDate}
          onChange={setSelectedDate}
          maxDate={dayjs()}
          slotProps={{ textField: { size: 'small', fullWidth: true } }}
        />
        <Button
          variant="contained"
          color="error"
          fullWidth
          onClick={handleConfirm}
          disabled={!selectedDate || !selectedDate.isValid()}
        >
          End Sponsorship
        </Button>
      </Stack>
    </StandardDialog>
  );
};

export default EndSponsorshipDialog;
