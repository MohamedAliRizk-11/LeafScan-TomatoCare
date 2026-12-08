
# Critical Input Validation Audit

**Audit date:** 2026-12-01

## Purpose

This document records the input validation checks performed for the TomatoCare project.

## Validation checks

- Reject empty or invalid image inputs.
- Reject completely black or white images.
- Reject uniform images with insufficient visual information.
- Reject blurred or low-quality images.
- Reject unsupported image inputs.
- Apply prediction confidence and feature-distance validation before returning a prediction.

## Expected behavior

Invalid or unsupported images should be rejected with a clear error response instead of returning an unreliable disease prediction.

## Scope

The audit covers the input validation and prediction rejection behavior implemented in the TomatoCare API.