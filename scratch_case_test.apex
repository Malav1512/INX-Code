try {
    Case c = new Case(
        Subject = 'Test LWC Portal Case',
        Priority = 'High',
        Type = 'Technical',
        Description = 'Test description'
    );
    insert c;
    System.debug('SUCCESS_CASE_ID: ' + c.Id);
} catch (Exception e) {
    System.debug('ERROR_MESSAGE: ' + e.getMessage());
}
