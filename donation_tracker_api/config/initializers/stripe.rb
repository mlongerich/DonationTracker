# frozen_string_literal: true

# Stripe API key for the automatic donation sync (StripeGateway).
# Use a restricted key with read access only. See docs/stripe-sync.md.
Stripe.api_key = ENV["STRIPE_API_KEY"] if ENV["STRIPE_API_KEY"].present?
