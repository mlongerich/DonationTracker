describe('Admin Stripe review', () => {
  beforeEach(() => {
    cy.login();
    cy.cleanDb();
    cy.intercept('GET', '**/api/stripe_review_flags', {
      stripe_review_flags: [
        {
          id: 7,
          record_type: 'Child',
          record_id: 1,
          record_name: 'Somchai',
          record_email: null,
          reason: 'New child from Stripe',
          created_at: '2027-01-02T00:00:00Z',
        },
      ],
    });
    cy.intercept('GET', '**/api/admin/stripe_pending_charges', {
      stripe_pending_charges: [],
    });
    cy.intercept('DELETE', '**/api/stripe_review_flags/7', {
      statusCode: 204,
    }).as('clearFlag');
    cy.visit('/admin');
  });

  it('clears a new child once an admin says it looks good', () => {
    cy.contains('Somchai').should('be.visible');
    cy.contains('button', 'Looks good').click();
    cy.wait('@clearFlag');
    cy.contains('Somchai').should('not.exist');
  });
});
