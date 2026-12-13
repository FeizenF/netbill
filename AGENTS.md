# NetBill - Project Refinement and Development Instructions

**Project Title:** Rancang Bangun Aplikasi Android Manajemen Billing dan Layanan Internet Pelanggan Berbasis Flutter

## 1. Project Objective

Develop NetBill into a complete, reliable, and deployment-ready Android application for a small local Internet Service Provider (ISP) or RT/RW Net business.

The application must provide practical customer services, billing management, payment verification, service management, and complaint handling.

The primary focus is the **customer experience**. The customer interface must feel like a real commercial service application: clean, intuitive, consistent, accessible, and easy to use.

The admin interface must remain functional and straightforward. Do not spend unnecessary development effort on admin visual design.

This is an existing Flutter project. Improve and extend the current implementation. Do not create a new project or discard working features.

## 2. Mandatory Working Rules

Before modifying any code:

1. Inspect the entire existing project, including source files, dependencies, documentation, database implementation, routing, and state management.
2. Read AGENTS.md and all existing project documentation.
3. Identify the current architecture, implemented features, incomplete features, technical problems, and inconsistencies.
4. Check whether existing implementations can be reused.
5. Compare the current implementation with the requirements in this document.
6. Prepare a development plan with clearly defined phases, tasks, dependencies, and acceptance criteria.
7. Present the audit findings and proposed plan, then WAIT for my approval.

Do not modify source code before receiving approval.

Additional rules:

- Preserve existing working functionality.
- Do not replace existing architecture without a clear technical reason.
- Do not introduce unnecessary dependencies.
- Do not duplicate models, repositories, services, or state management solutions.
- Do not create fake functionality or buttons that do nothing.
- Do not mark a feature complete until its entire user flow works.
- Never delete existing user data or perform destructive database migrations.
- Do not commit changes unless explicitly requested.

## 3. Technology and Architecture

Required technology:

- Flutter and Dart.
- Android as the primary deployment platform.
- Material 3.
- SQLite using sqflite.
- Local file storage for uploaded images.
- One consistent state management solution. Preserve the existing solution if it is suitable.
- Indonesian locale: id_ID.

SQLite is the ONLY application database.

Do not introduce:

- Firebase.
- Supabase.
- Remote databases.
- Backend servers.
- REST APIs.
- Cloud synchronization.
- External payment gateways.
- Fake push notification services.

### Important deployment limitation

This version uses a local SQLite database on one Android device.

Admin and customer accounts share the same local application database. The application is designed for local operation and demonstration of a small ISP billing workflow.

Do not claim that multiple independent customer devices can synchronize data automatically. This requires a backend and is outside the current project scope.

The architecture should remain maintainable so that a backend could potentially be introduced in a future project version without unnecessarily coupling business logic to SQLite.

## 4. Application Roles

The application has two roles:

### Customer

The primary user of NetBill.

Customer interface priorities:

- Easy navigation.
- Clear billing information.
- Simple payment submission.
- Understandable service status.
- Accessible complaint reporting.
- Minimal unnecessary interaction.

### Admin

Responsible for managing customers, packages, invoices, payments, services, complaints, and application settings.

Admin screens should use simple Material components, forms, lists, and confirmation dialogs.

Do not build elaborate admin dashboards, charts, decorative statistics, or complex visualizations.

## 5. Customer Features

### 5.1 Authentication

- Login using phone number or customer number and password.
- Persistent local session after application restart.
- Logout functionality.
- Password change.
- Forgot password instructions directing customers to contact the administrator through WhatsApp.
- Role-based access.
- Prevent customers from accessing other customers' data.

Use a suitable password hashing implementation. Never store plaintext passwords.

### 5.2 Customer Home

The home screen is the most important screen in the application.

Display:

- Customer name.
- Service status: Active, Isolated, or Discontinued.
- A short explanation of the current service status.
- Current monthly invoice.
- Outstanding amount.
- Due date and remaining days.
- A prominent Pay Bill action.
- Active Internet package.
- Internet speed and monthly price.
- Last payment information.
- Notification icon.

The billing section must be the main visual focus.

Do not fill the home screen with unnecessary cards, shortcuts, decorative statistics, or promotional content.

### 5.3 Bills and Payments

Customers must be able to:

- View invoices by month.
- View invoice details.
- See billing periods and due dates.
- Understand invoice status:
  - Unpaid.
  - Pending Verification.
  - Paid.
  - Rejected.
- View payment history.
- View rejection reasons.
- Resubmit rejected payment evidence.

Payment submission workflow:

1. Customer opens an unpaid invoice.
2. Application displays the administrator's bank account or QRIS information.
3. Customer can copy the account number.
4. Customer selects a payment proof image from the gallery or camera.
5. Application displays an image preview.
6. Customer submits the payment proof.
7. Invoice status changes to Pending Verification.
8. Admin can approve or reject the submission.
9. Customer can see the updated status.

Paid invoices must have a shareable payment receipt generated locally.

Prevent duplicate submissions and duplicate payments.

### 5.4 Packages and Services

Customers can:

- Browse available Internet packages.
- View package names, speeds, and prices.
- Submit upgrade requests.
- Submit downgrade requests.
- View installation fees.
- Submit new installation requests.

Package changes must require admin approval.

### 5.5 Help and Complaints

Customers can:

- Report Internet connection problems.
- Select a complaint category.
- Enter a problem description.
- Attach an optional image.
- View complaint history.
- Track complaint status:
  - Received.
  - In Progress.
  - Resolved.
- View technician information and visit schedules when available.
- Contact the administrator through WhatsApp.

### 5.6 Notifications

Provide an in-app notification center for:

- New invoices.
- Upcoming due dates.
- Payment approval.
- Payment rejection.
- Complaint updates.
- Service status changes.
- Important announcements.

Use local notifications for scheduled billing reminders where supported.

Do not pretend to provide remote push notifications without a server.

### 5.7 Account

Display:

- Customer name.
- Customer number.
- Installation address.
- Phone number.
- Active Internet package.
- Router information when available.

Allow customers to update their phone number and password.

## 6. Admin Features

Keep the admin interface simple and functional.

Admin must be able to:

### Customer Management
- Create customers.
- Edit customer information.
- View customer details.
- Change customer service status.
- Manage customer credentials.

### Package Management
- Create Internet packages.
- Edit package names, speeds, and prices.
- Activate or deactivate packages.

### Billing Management
- Generate monthly invoices for all eligible active customers.
- Prevent duplicate invoices for the same customer and billing period.
- View invoice lists.
- View unpaid and paid invoices.

### Payment Management
- Review submitted payment evidence.
- Approve payments.
- Reject payments with a mandatory reason.
- View payment history.

### Service Management
- Isolate or reactivate customer services.
- Handle installation requests.
- Handle package change requests.

### Complaint Management
- View customer complaints.
- Update complaint status.
- Assign technician information.
- Set visit schedules.
- Respond to complaints.

### Application Settings
- Configure bank account information.
- Configure QRIS information or its local image.
- Configure administrator WhatsApp number.
- Configure billing due dates.
- Create local announcements.

No elaborate admin dashboard is necessary.

## 7. Database and Data Integrity

Use SQLite with foreign key constraints, schema versioning, and proper database migrations.

Review the existing database before making changes.

Required logical entities:

- users
- customers
- internet_packages
- invoices
- payments
- complaints
- notifications
- package_change_requests
- installation_requests
- payment_methods
- settings
- activity_logs

The existing database may already use different table names. Reconcile the existing schema with these requirements instead of blindly recreating everything.

Database requirements:

- Use integer values for Indonesian Rupiah.
- Store image paths in SQLite, not image binary data.
- Store uploaded images inside the application's private storage directory.
- Enforce one invoice per customer per billing period using a UNIQUE constraint.
- Use database transactions for operations involving both invoices and payments.
- Prevent duplicate payment verification.
- Validate foreign key relationships.
- Implement safe database migrations.
- Preserve existing user data during upgrades.
- Add appropriate indexes for frequently queried fields.

All database access must go through repositories.

Widgets must never directly execute SQLite queries.

## 8. UI/UX Design Requirements

The customer interface must look like a professionally designed Android service application.

Design direction:

- Calm.
- Clean.
- Trustworthy.
- Practical.
- Consistent.
- Mobile-first.

### Colors

| Purpose | Color |
|---|---|
| Primary | #0B5CAD |
| Background | #F5F7F9 |
| Surface | #FFFFFF |
| Main Text | #17212B |
| Success / Active | #1F7A4D |
| Pending | #9A6200 |
| Error / Isolated | #B3362D |

Status indicators must always include readable text and an appropriate icon. Never rely on color alone.

### Typography

Use Plus Jakarta Sans.

Store font files locally in assets/fonts.

The invoice amount on the customer home screen should be the most visually prominent text.

### Layout

- Customer bottom navigation: Home, Bills, Help, Account.
- Notification access through a bell icon on Home.
- Screen padding: 16dp.
- Spacing based on multiples of 4.
- Main content block radius: 12dp.
- Button radius: 8dp.
- Minimum touch target: 48dp.
- Minimum body text size: 14sp.
- Use simple lists and dividers instead of excessive nested cards.

### Strictly Avoid

- Generic AI-generated dashboard layouts.
- Purple-blue gradients.
- Glassmorphism.
- Heavy shadows.
- Colorful icon grids.
- Decorative statistics.
- Unnecessary illustrations.
- Excessive animations.
- Marketing-style greetings.
- Lorem ipsum.
- Excessive card nesting.
- Emoji as interface icons.

Use clear Indonesian language.

Examples:

- "Kirim bukti", not "Submit".
- "Tagihan bulan ini", not "Current Billing".
- "Coba lagi" for retry actions.
- "Belum ada tagihan" for empty billing lists.

The admin interface does not need the same visual refinement as the customer interface.

## 9. Application Behavior

Every relevant screen must handle:

- Loading state.
- Empty state.
- Error state with retry action.
- Success feedback.

Additional requirements:

- Clear form validation.
- Prevent duplicate submissions.
- Confirmation dialogs for important actions.
- Proper Android back navigation.
- No layout overflow on small screens.
- Support larger system font sizes.
- Consistent error messages.
- Proper keyboard handling.
- Appropriate loading indicators.
- No decorative buttons without functionality.

Include:

- NetBill application icon.
- Simple splash screen.
- Correct application name.
- Appropriate Android application metadata.

## 10. Security and Local Data

- Store passwords using secure password hashing.
- Do not hardcode real credentials or secret keys.
- Restrict customer access to their own records through application-level authorization.
- Validate all user inputs.
- Validate uploaded file types and sizes.
- Use private application storage for payment evidence.
- Avoid exposing sensitive information in logs.
- Include demo accounts and sample data only in debug mode.
- Document demo credentials in README.md.

Remember that local SQLite and application-level authorization do not provide server-enforced security against someone with direct access to the device or application data.

## 11. Required End-to-End Testing

The following workflows must work completely:

1. Admin creates an invoice.
2. Customer sees the invoice.
3. Customer submits payment evidence.
4. Invoice changes to Pending Verification.
5. Admin rejects payment with a reason.
6. Customer sees the rejection reason and resubmits evidence.
7. Admin approves payment.
8. Invoice changes to Paid.
9. Customer can view and share the payment receipt.
10. Admin isolates a customer.
11. Customer home screen displays the updated service status.
12. Customer submits a complaint.
13. Admin updates complaint status.
14. Customer sees the updated complaint status.
15. Data remains available after the application is closed and reopened.

Also test:

- Duplicate invoice prevention.
- Invalid payment submissions.
- Invalid login credentials.
- Unauthorized customer access.
- Empty data states.
- Database migration from the existing schema.
- Image storage and retrieval.
- Application behavior after interrupted operations.

## 12. Development Phases

Follow these phases in order.

### Phase 1 - Existing Project Audit and Planning
Inspect the current project and prepare a complete development plan.

### Phase 2 - Architecture and Foundation Refinement
Improve the existing structure, theme, shared components, database, and repositories where necessary.

### Phase 3 - Authentication and Customer Data
Complete local login, session persistence, role authorization, customer models, and customer data management.

### Phase 4 - Customer Home and Billing
Implement the customer home screen, invoice list, invoice details, payment submission, and payment history.

### Phase 5 - Customer Services
Implement packages, installation requests, package change requests, complaints, account management, and notifications.

### Phase 6 - Admin Operations
Implement customer management, package management, invoice generation, payment verification, service management, complaints, and application settings.

### Phase 7 - Integration and End-to-End Testing
Test all complete workflows, database integrity, persistence, and application behavior.

### Phase 8 - Finalization and Android Deployment
- Resolve critical analyzer issues.
- Run flutter analyze.
- Run flutter test.
- Test on an Android emulator or physical Android device.
- Run flutter build apk --release.
- Verify release APK installation and functionality.
- Update README.md with setup instructions, features, database information, limitations, and demo accounts.
- Document the APK build process.

## 13. Completion Criteria

NetBill must not be considered complete merely because the application builds.

The project is complete only when:

- Customer workflows work end to end.
- Admin operations work end to end.
- Data integrity is maintained.
- Data persists after application restarts.
- Customer data access is restricted by role.
- All important buttons and actions work.
- UI is consistent and responsive.
- No critical runtime errors remain.
- Tests cover important business workflows.
- Release APK builds successfully.
- Release APK can be installed and used on Android.
- Documentation accurately describes the implemented application.

## Final Instruction

Start with Phase 1 only.

Inspect the existing project and documentation. Present:

1. Existing project structure.
2. Current dependencies.
3. Current database implementation.
4. Existing state management and routing.
5. Completed and incomplete features.
6. Technical issues and architectural inconsistencies.
7. Proposed development phases.
8. Risks and limitations.
9. Acceptance criteria for each phase.

Do not modify any source code until I review and approve the audit and development plan.