import {
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  Paper,
  Button,
  Typography,
} from '@mui/material';
import { Sponsorship } from '../types';
import { formatCurrency } from '../utils/currency';

interface SponsorshipListProps {
  sponsorships: Sponsorship[];
  onDelete: (id: number) => void;
  onEnd: (id: number) => void;
  onReactivate: (id: number) => void;
  onEdit: (sponsorship: Sponsorship) => void;
}

const SponsorshipList: React.FC<SponsorshipListProps> = ({
  sponsorships,
  onDelete,
  onEnd,
  onReactivate,
  onEdit,
}) => {
  if (sponsorships.length === 0) {
    return (
      <Typography variant="body1" color="text.secondary">
        No sponsorships found
      </Typography>
    );
  }

  return (
    <TableContainer component={Paper}>
      <Table>
        <TableHead>
          <TableRow>
            <TableCell>Donor</TableCell>
            <TableCell>Child</TableCell>
            <TableCell>Monthly Amount</TableCell>
            <TableCell>Start Date</TableCell>
            <TableCell>Last Donation</TableCell>
            <TableCell>Status</TableCell>
            <TableCell>Actions</TableCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {sponsorships.map((sponsorship) => (
            <TableRow key={sponsorship.id}>
              <TableCell>{sponsorship.donor_name}</TableCell>
              <TableCell>{sponsorship.child_name}</TableCell>
              <TableCell>
                {formatCurrency(Number(sponsorship.monthly_amount))}
              </TableCell>
              <TableCell>{sponsorship.start_date || 'Not set'}</TableCell>
              <TableCell>
                {sponsorship.last_donation_date || 'No donations yet'}
              </TableCell>
              <TableCell>{sponsorship.active ? 'Active' : 'Ended'}</TableCell>
              <TableCell>
                {sponsorship.active ? (
                  sponsorship.donations_count === 0 ? (
                    <Button
                      variant="outlined"
                      size="small"
                      color="error"
                      onClick={() => onDelete(sponsorship.id)}
                      sx={{ mr: 1 }}
                    >
                      Delete
                    </Button>
                  ) : (
                    <Button
                      variant="outlined"
                      size="small"
                      color="warning"
                      onClick={() => onEnd(sponsorship.id)}
                      sx={{ mr: 1 }}
                    >
                      End
                    </Button>
                  )
                ) : (
                  <Button
                    variant="outlined"
                    size="small"
                    color="success"
                    onClick={() => onReactivate(sponsorship.id)}
                    sx={{ mr: 1 }}
                  >
                    Reactivate
                  </Button>
                )}
                <Button
                  variant="outlined"
                  size="small"
                  onClick={() => onEdit(sponsorship)}
                >
                  Edit
                </Button>
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </TableContainer>
  );
};

export default SponsorshipList;
