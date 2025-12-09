-- ========================================
-- Email integration setup
-- ========================================
-- Switch to the tools schema for creating custom tools
use role accountadmin;
use database lereta_demo;
use schema public;

-- Create a notification integration for sending emails
-- This allows snowflake to send emails through its built-in email service
create or replace notification integration snowflake_intelligence_email_integration
  type=email
  enabled=true
  default_subject = 'snowflake cortex demo';

-- ========================================
-- Email sending procedure
-- ========================================
-- Create a stored procedure that wraps snowflake's email sending functionality
-- This makes it easier for agents and applications to send emails
create or replace procedure send_email(
    recipient_email varchar,    -- Email address of the recipient
    subject varchar,            -- Email subject line
    body varchar                -- Email body content
)
returns varchar
language python
runtime_version = '3.12'
packages = ('snowflake-snowpark-python')
handler = 'send_email'
as
$$
def send_email(session, recipient_email, subject, body):
    """
    send an email using snowflake's built-in email integration.

    args:
        session: snowpark session object
        recipient_email: email address to send to
        subject: email subject line
        body: email body content

    returns:
        success or error message
    """
    try:
        # escape single quotes in the body to prevent sql injection
        escaped_body = body.replace("'", "''")

        # execute the system procedure call to send the email
        session.sql(f"""
            call system$send_email(
                'snowflake_intelligence_email_integration', -- Name of the notification integration
                '{recipient_email}',             -- Recipient email address
                '{subject}',                     -- Email subject
                '{escaped_body}'                 -- Email body (escaped)
            )
        """).collect()

        return "email sent successfully"
    except exception as e:
        return f"error sending email: {str(e)}"
$$;