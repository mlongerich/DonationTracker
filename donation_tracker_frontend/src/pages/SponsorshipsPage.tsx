import React, { useState, useEffect } from 'react';
import {
  Container,
  Typography,
  Card,
  CardContent,
  Box,
  Alert,
  TextField,
  Checkbox,
  FormControlLabel,
  Pagination,
  Button,
  Stack,
} from '@mui/material';
import { SponsorshipFormData, Sponsorship } from '../types';
import SponsorshipList from '../components/SponsorshipList';
import SponsorshipForm from '../components/SponsorshipForm';
import EndSponsorshipDialog from '../components/EndSponsorshipDialog';
import EditSponsorshipDialog from '../components/EditSponsorshipDialog';
import StandardDialog from '../components/StandardDialog';
import { useDebouncedValue, useSponsorships } from '../hooks';
import apiClient from '../api/client';

const SponsorshipsPage: React.FC = () => {
  const [page, setPage] = useState(1);
  const [error, setError] = useState<string | null>(null);
  const [searchQuery, setSearchQuery] = useState('');
  const debouncedQuery = useDebouncedValue(searchQuery, 300);
  const [showEnded, setShowEnded] = useState(false);

  const [endDialogOpen, setEndDialogOpen] = useState(false);
  const [editDialogOpen, setEditDialogOpen] = useState(false);
  const [deleteDialogOpen, setDeleteDialogOpen] = useState(false);
  const [targetSponsorship, setTargetSponsorship] =
    useState<Sponsorship | null>(null);

  const {
    sponsorships,
    paginationMeta,
    fetchSponsorships,
    deleteSponsorship,
    endSponsorship,
    reactivateSponsorship,
    updateSponsorship,
  } = useSponsorships();

  const refreshList = () => {
    fetchSponsorships({ page, perPage: 25, search: debouncedQuery, showEnded });
  };

  useEffect(() => {
    refreshList();
  }, [page, debouncedQuery, showEnded, fetchSponsorships]);

  useEffect(() => {
    setPage(1);
  }, [debouncedQuery, showEnded]);

  const handleDeleteClick = (id: number) => {
    const s = sponsorships.find((sp) => sp.id === id) || null;
    setTargetSponsorship(s);
    setDeleteDialogOpen(true);
  };

  const handleDeleteConfirm = async () => {
    if (!targetSponsorship) return;
    const result = await deleteSponsorship(targetSponsorship.id);
    if (result.success) {
      setDeleteDialogOpen(false);
      setTargetSponsorship(null);
      refreshList();
    } else {
      setError(result.error || 'Failed to delete sponsorship');
      setDeleteDialogOpen(false);
    }
  };

  const handleEndClick = (id: number) => {
    const s = sponsorships.find((sp) => sp.id === id) || null;
    setTargetSponsorship(s);
    setEndDialogOpen(true);
  };

  const handleEndConfirm = async (endDate: string) => {
    if (!targetSponsorship) return;
    const result = await endSponsorship(targetSponsorship.id, endDate);
    if (result.success) {
      setEndDialogOpen(false);
      setTargetSponsorship(null);
      refreshList();
    } else {
      throw new Error(result.error);
    }
  };

  const handleReactivate = async (id: number) => {
    const result = await reactivateSponsorship(id);
    if (result.success) {
      refreshList();
    } else {
      setError(result.error || 'Failed to reactivate sponsorship');
    }
  };

  const handleEditClick = (sponsorship: Sponsorship) => {
    setTargetSponsorship(sponsorship);
    setEditDialogOpen(true);
  };

  const handleEditConfirm = async (data: {
    monthly_amount?: number;
    start_date?: string;
  }) => {
    if (!targetSponsorship) return;
    const result = await updateSponsorship(targetSponsorship.id, data);
    if (result.success) {
      setEditDialogOpen(false);
      setTargetSponsorship(null);
      refreshList();
    } else {
      throw new Error(result.error);
    }
  };

  const handleCreateSponsorship = async (data: SponsorshipFormData) => {
    try {
      await apiClient.post('/api/sponsorships', { sponsorship: data });
      refreshList();
      setError(null);
    } catch (err: any) {
      if (err.response?.status === 422) {
        const errorMsg =
          err.response.data.errors?.base?.[0] ||
          'This sponsorship already exists';
        setError(errorMsg);
      } else {
        setError('Failed to create sponsorship');
      }
    }
  };

  return (
    <Container maxWidth="lg">
      <Typography variant="h4" component="h1" gutterBottom>
        Sponsorships
      </Typography>

      {error && (
        <Alert severity="error" sx={{ mb: 2 }} onClose={() => setError(null)}>
          {error}
        </Alert>
      )}

      <Card sx={{ mb: 3 }}>
        <CardContent>
          <Typography variant="h6" component="h2" gutterBottom>
            Create New Sponsorship
          </Typography>
          <SponsorshipForm
            onSubmit={handleCreateSponsorship}
            childId={undefined}
          />
        </CardContent>
      </Card>

      <Box sx={{ mb: 3 }}>
        <TextField
          fullWidth
          size="small"
          placeholder="Search donor or child name..."
          value={searchQuery}
          onChange={(e) => setSearchQuery(e.target.value)}
          sx={{ mb: 2 }}
        />
        <FormControlLabel
          control={
            <Checkbox
              checked={showEnded}
              onChange={(e) => setShowEnded(e.target.checked)}
            />
          }
          label="Show Ended Sponsorships"
        />
      </Box>

      <SponsorshipList
        sponsorships={sponsorships}
        onDelete={handleDeleteClick}
        onEnd={handleEndClick}
        onReactivate={handleReactivate}
        onEdit={handleEditClick}
      />

      {paginationMeta && paginationMeta.total_count > 0 && (
        <Box
          sx={{
            mt: 3,
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'center',
          }}
        >
          <Typography variant="body2" color="text.secondary">
            Showing {(page - 1) * 25 + 1}-
            {Math.min(page * 25, paginationMeta.total_count)} of{' '}
            {paginationMeta.total_count} sponsorships
          </Typography>
          {paginationMeta.total_pages > 1 && (
            <Pagination
              count={paginationMeta.total_pages}
              page={page}
              onChange={(_e, value) => setPage(value)}
              color="primary"
            />
          )}
        </Box>
      )}

      <StandardDialog
        open={deleteDialogOpen}
        onClose={() => setDeleteDialogOpen(false)}
        title="Delete Sponsorship"
        maxWidth="xs"
      >
        <Stack spacing={2}>
          <Typography>
            Delete this sponsorship permanently? This cannot be undone.
          </Typography>
          <Stack direction="row" spacing={1} justifyContent="flex-end">
            <Button onClick={() => setDeleteDialogOpen(false)}>Cancel</Button>
            <Button
              variant="contained"
              color="error"
              onClick={handleDeleteConfirm}
            >
              Delete
            </Button>
          </Stack>
        </Stack>
      </StandardDialog>

      <EndSponsorshipDialog
        open={endDialogOpen}
        onClose={() => setEndDialogOpen(false)}
        onConfirm={handleEndConfirm}
      />

      <EditSponsorshipDialog
        open={editDialogOpen}
        sponsorship={targetSponsorship}
        onClose={() => setEditDialogOpen(false)}
        onConfirm={handleEditConfirm}
      />
    </Container>
  );
};

export default SponsorshipsPage;
