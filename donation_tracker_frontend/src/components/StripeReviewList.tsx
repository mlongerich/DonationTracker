import React from 'react';
import {
  Alert,
  Box,
  Button,
  Card,
  CardContent,
  Chip,
  Stack,
  Typography,
} from '@mui/material';
import type { StripePendingCharge, StripeReviewFlag } from '../types';
import { formatCurrency } from '../utils/currency';

interface Props {
  flags: StripeReviewFlag[];
  pendingCharges: StripePendingCharge[];
  error: string | null;
  onLooksGood: (flagId: number) => void;
}

const StripeReviewList: React.FC<Props> = ({
  flags,
  pendingCharges,
  error,
  onLooksGood,
}) => {
  if (!error && flags.length === 0 && pendingCharges.length === 0) return null;

  return (
    <Box sx={{ mb: 4 }}>
      <Typography variant="h6" gutterBottom>
        From Stripe
      </Typography>

      {error && (
        <Alert severity="error" sx={{ mb: 2 }}>
          {error}
        </Alert>
      )}

      <Stack spacing={2}>
        {flags.map((flag) => (
          <Card key={`flag-${flag.id}`} variant="outlined">
            <CardContent>
              <Stack
                direction={{ xs: 'column', sm: 'row' }}
                justifyContent="space-between"
                alignItems="start"
                spacing={1}
              >
                <Box>
                  <Chip
                    label={
                      flag.record_type === 'Donor' ? 'New donor' : 'New child'
                    }
                    color="info"
                    size="small"
                    sx={{ mb: 1 }}
                  />
                  <Typography variant="h6">{flag.record_name}</Typography>
                  {flag.record_email && (
                    <Typography variant="body2" color="text.secondary">
                      {flag.record_email}
                    </Typography>
                  )}
                  <Typography variant="body2" sx={{ mt: 1 }}>
                    {flag.reason}
                  </Typography>
                </Box>
                <Button
                  variant="outlined"
                  aria-label={`Looks good: ${flag.record_name}`}
                  onClick={() => onLooksGood(flag.id)}
                  sx={{ flexShrink: 0 }}
                >
                  Looks good
                </Button>
              </Stack>
            </CardContent>
          </Card>
        ))}

        {pendingCharges.map((charge) => (
          <Card key={`charge-${charge.id}`} variant="outlined">
            <CardContent>
              <Stack
                direction="row"
                justifyContent="space-between"
                alignItems="start"
              >
                <Box>
                  <Chip
                    label="Not imported"
                    color="warning"
                    size="small"
                    sx={{ mb: 1 }}
                  />
                  <Typography variant="h6">
                    {charge.donor_name || charge.donor_email || 'Unknown donor'}
                  </Typography>
                  <Typography variant="body2" color="text.secondary">
                    {charge.charge_date}
                  </Typography>
                  <Typography variant="body2" sx={{ mt: 1 }}>
                    {charge.reason}
                  </Typography>
                </Box>
                <Typography variant="h6">
                  {formatCurrency(charge.amount)}
                </Typography>
              </Stack>
            </CardContent>
          </Card>
        ))}
      </Stack>
    </Box>
  );
};

export default StripeReviewList;
