/**
 * @description       : 
 * @author            : ChangeMeIn@UserSettingsUnder.SFDoc
 * @group             : 
 * @last modified on  : 07-08-2026
 * @last modified by  : ChangeMeIn@UserSettingsUnder.SFDoc
**/
public with sharing class QuoteTriggerHandler {
    public static Boolean hasRun = false;
    public static Boolean checkButton = true;
    public static boolean callApprovalProcess = false;

    // ✅ ADD THIS — Clone bypass flag for Multi_SI_IPQ_Clone action
    public static Boolean isCloneAction = false;

    public static void evaluateApprovalSALES(
        Map<Id, Quote> oldMap,
        List<Quote> quotes
    ) {
        System.debug('=== evaluateApprovalSALES START ===');
        System.debug('approval old quotes: ' + oldMap);
        System.debug('approval new quotes: ' + quotes);
        List<Quote> quotesToUpdate = new List<Quote>();
        Set<Id> quoteIdsToCheck = new Set<Id>();

        // STEP 1: Identify quotes moving to In Review
        for (Quote q : quotes) {
            Quote oldQuote = oldMap.get(q.Id);

            if (oldQuote == null) continue;

            if (q.Status != oldQuote.Status &&
                q.Status == 'In Review') {

                quoteIdsToCheck.add(q.Id);
            }
        }

        // STEP 2: Find Quotes having any QLI Margin < 0
        Set<Id> quotesWithNegativeLineMargin = new Set<Id>();

        if (!quoteIdsToCheck.isEmpty()) {
            for (QuoteLineItem qli : [
                SELECT Id, QuoteId, Margin__c,ListPrice
                FROM QuoteLineItem
                WHERE QuoteId IN :quoteIdsToCheck
                AND Margin__c < 0 AND ListPrice != 0
            ]) {
                quotesWithNegativeLineMargin.add(qli.QuoteId);
            }
        }

        // STEP 3: Main Logic
        for (Quote q : quotes) {

            ProcessInstance[] processInstance = [SELECT Id, TargetObjectId FROM ProcessInstance WHERE Status = 'Pending' and TargetObjectId =:q.Id Limit 1];
            Quote oldQuote = oldMap.get(q.Id);
            if (oldQuote == null) continue;
            System.debug('processInstance: ' + processInstance);
            System.debug('oldQuote.IPQ_Sub_Stage__c: ' + oldQuote.IPQ_Sub_Stage__c);
            System.debug('q.IPQ_Sub_Stage__c: ' + q.IPQ_Sub_Stage__c);
            System.debug('q.IPQ_Approval_Submitted__c: ' + q.IPQ_Approval_Submitted__c);
            System.debug('processInstance.isEmpty(): ' + processInstance.isEmpty());

            if (
                q.IPQ_Sub_Stage__c != oldQuote.IPQ_Sub_Stage__c &&
                q.IPQ_Sub_Stage__c == 'IPQ Submitted' &&
                q.IPQ_Approval_Submitted__c == false &&
                processInstance.isEmpty()
            ) {
                if (!Test.isRunningTest()) {
                    Approval.ProcessSubmitRequest ipqReq = new Approval.ProcessSubmitRequest();
                    ipqReq.setObjectId(q.Id);
                    ipqReq.setComments('Submitted for IPQ approval');
                    // Let Salesforce auto-detect approval by entry criteria
                    Approval.ProcessResult ipqResult = Approval.process(ipqReq);
            
                    if (!ipqResult.isSuccess()) {
                        q.addError(
                            'IPQ Approval submission failed: ' +
                            ipqResult.getErrors()[0].getMessage()
                        );
                    } 
                }
                continue;
            }
            if (q.Status != oldQuote.Status &&
                q.Status == 'In Review'  && processInstance.isEmpty()) {

                Boolean requireApproval = false;

                System.debug('Quote Margin: ' + q.Total_Margin__c);

                // FIRST CONDITION → Quote Margin
                if (q.Total_Margin__c != null &&
                    q.Total_Margin__c < 0) {

                    requireApproval = true;
                    System.debug('Require approval due to Quote margin');
                }

                // SECOND CONDITION → QLI Margin
                else if(quotesWithNegativeLineMargin.contains(q.Id)) {

                    requireApproval = true;
                    System.debug('Require approval due to QLI margin');
                }
                if (requireApproval) {
                    System.debug('Submitting quote for approval');

                    //if (!Test.isRunningTest()) {
                        Approval.ProcessSubmitRequest req =
                            new Approval.ProcessSubmitRequest();
                        req.setObjectId(q.Id);
                        req.setComments(
                            'Submitted automatically because margin is below 0'
                        );

                        Approval.ProcessResult result =
                            Approval.process(req);

                        System.debug('Approval Result Success: ' + result.isSuccess());

                        if (!result.isSuccess()) {
                            System.debug(
                                'Approval Error: ' +
                                result.getErrors()[0].getMessage()
                            );
                            q.addError(
                                'Approval submission failed: ' +
                                result.getErrors()[0].getMessage()
                            );
                        }
                    //} 
                    else {
                        System.debug('Test context — skipping approval submission');
                    }
                } else {
                    quotesToUpdate.add(new Quote(
                            Id = q.Id,
                            show_Button__c = true,
                            status = 'Approved'
                        ));
                }
            }
        }

        if (!quotesToUpdate.isEmpty()) {
            System.debug('Updating Quotes: ' + quotesToUpdate);
            update quotesToUpdate;
        }

        System.debug('=== evaluateApprovalSALES END ===');
    }

    public static void evaluateApprovalRLM(Map<Id, Quote> oldMap, List<Quote> quotes) {
        List<Quote> quotesToUpdate = new List<Quote>();
    
        for (Quote q : quotes) {
            ProcessInstance[] processInstance = [SELECT Id, TargetObjectId FROM ProcessInstance WHERE Status = 'Pending' and TargetObjectId =:q.Id Limit 1];
            Quote oldQuote = oldMap.get(q.Id);
    
            if (
                q.IPQ_Sub_Stage__c != oldQuote.IPQ_Sub_Stage__c &&
                q.IPQ_Sub_Stage__c == 'IPQ Submitted' &&
                q.IPQ_Approval_Submitted__c == false &&
                processInstance.isEmpty()
            ) {
                if (!Test.isRunningTest()) {
                    Approval.ProcessSubmitRequest ipqReq = new Approval.ProcessSubmitRequest();
                    ipqReq.setObjectId(q.Id);
                    ipqReq.setComments('Submitted for IPQ approval');
                    // Let Salesforce auto-detect approval by entry criteria
                    Approval.ProcessResult ipqResult = Approval.process(ipqReq);
            
                    if (!ipqResult.isSuccess()) {
                        q.addError(
                            'IPQ Approval submission failed: ' +
                            ipqResult.getErrors()[0].getMessage()
                        );
                    } 
                }
                continue;
            }
          if (q.Status != oldQuote.Status && q.Status == 'In Review' && processInstance.isEmpty()) {
                System.debug('Quote Margin' +q.RLM_Quote_Margin__c);
                if (q.RLM_Quote_Margin__c < 0 ){
                    callApprovalProcess = true;
                    System.debug('IN IF 1ST');
                }else{
                    
                    QuoteLineItem[] quoteLineItems = [
                        SELECT Id,
                               UnitPrice,
                               NetUnitPrice,
                               Margin__c,
                               List_Price__c,
                               PricebookEntry.Product2.Name,
                               ListPrice
                        FROM QuoteLineItem 
                        WHERE QuoteId = :q.Id
                    ];
    
                    for (QuoteLineItem qli : quoteLineItems) {
    
                        Decimal listPrice = (qli.ListPrice != null) ? qli.ListPrice : 0;
                        Decimal unitPrice = (qli.UnitPrice != null) ? qli.UnitPrice : 0;
                        Decimal netPrice  = (qli.NetUnitPrice != null) ? qli.NetUnitPrice : 0;
                        Decimal diff = unitPrice - netPrice;
    
                        System.debug('QLI Margin: ' + qli.Margin__c);
    
                        // 🔹 Condition 2: Line Margin < 0
                        if (qli.Margin__c != null && qli.Margin__c < 0) {
                            callApprovalProcess = true;
                            System.debug('Approval because QLI Margin < 0');
                            break;
                        }
    
                        // 🔹 Condition 3: Special Product Check
                        if (
                            qli.PricebookEntry.Product2.Name == 'ASC' &&
                            qli.List_Price__c != null &&
                            qli.NetUnitPrice != null &&
                            qli.List_Price__c > qli.NetUnitPrice
                            
                        ) {
                            callApprovalProcess = true;
                            System.debug('Approval because IXM Product rule triggered');
                            break;
                        }
    
                        // 🔹 🔥 NEW CONDITION (Your Requirement)
                        // If List Price = 0 AND (UnitPrice - NetUnitPrice) > 0
                        if (listPrice == 0 && diff > 0) {
                            callApprovalProcess = true;
                            System.debug('Approval because ListPrice = 0 and diff > 0');
                            break;
                        }
                    }
                }
                if(callApprovalProcess){
                    //if (!Test.isRunningTest()) {
                        // Don't specify ProcessDefinitionId - let Salesforce auto-detect the applicable approval process
                        // This is necessary when the approval process has no entry criteria
                        Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
                        req.setObjectId(q.Id);
                        req.setComments('Submitted automatically because margin is below 0');

                        Approval.ProcessResult result = Approval.process(req);

                        if (!result.isSuccess()) {
                            q.addError('Approval submission failed: ' + result.getErrors()[0].getMessage());
                        }
                 //   }
                } else {
                    // Auto-approve when callApprovalProcess is false (all margins are positive)
                    quotesToUpdate.add(new Quote(
                        Id = q.Id,
                        show_Button__c = true,
                        status = 'Approved'
                    ));
                }
            }
        }
    
        if (!quotesToUpdate.isEmpty()) {
            System.debug('Updating Quotes: ' + quotesToUpdate);
            update quotesToUpdate;
        }
    }
    
    
    /**
     * Syncs Opportunity with Quote when Quote status changes to 'Won'
     */
    public static void handleClosedWonSync(Map<Id, Quote> oldMap, List<Quote> quotes) {
        System.debug('Inside handleClosedWonSync method');
        Set<Id> oppIds = new Set<Id>();
        Map<Id, Id> quoteToOppMap = new Map<Id, Id>();

        for (Quote q : quotes) {
            Quote oldQuote = oldMap != null ? oldMap.get(q.Id) : null;
            
            // Check if Quote_Award_Status__c changed to 'Won'
            if (q.Quote_Award_Status__c == 'Closed-Won' && (oldQuote == null || oldQuote.Quote_Award_Status__c != 'Closed-Won')) {
                oppIds.add(q.OpportunityId);
                quoteToOppMap.put(q.Id, q.OpportunityId);
            }
        }

        if (oppIds.isEmpty()) {
            return;
        }

        // Query Opportunities to check current SyncedQuoteId
        Map<Id, Opportunity> oppMap = new Map<Id, Opportunity>([
            SELECT Id, SyncedQuoteId 
            FROM Opportunity 
            WHERE Id IN :oppIds
        ]);
        System.debug('oppMap: ' + oppMap);
        System.debug('quoteToOppMap: ' + quoteToOppMap);
        

        for (Id quoteId : quoteToOppMap.keySet()) {
            Id oppId = quoteToOppMap.get(quoteId);
            Opportunity opp = oppMap.get(oppId);
            System.debug('oppId: ' + oppId);
            System.debug('opp: ' + opp);
            System.debug('quoteId: ' + quoteId);
            System.debug('opp.SyncedQuoteId: ' + opp.SyncedQuoteId);


            // Sync if not already synced with THIS quote
            if (opp != null && opp.SyncedQuoteId != quoteId) {
                System.debug('Enqueuing SyncQuoteJob for Opp: ' + oppId + ' and Quote: ' + quoteId);
                // True because we want to refresh the page after the Won Quote sync
                ID jobID = System.enqueueJob(new CreateQuoteHelper.SyncQuoteJob(oppId, quoteId,true));

                System.debug('Job ID: ' + jobID);
            }
        }
    }


    /**
     * @description Syncs IPQ Award Status → IPQ Sub Stage when sales user sets it to Closed - Won or Closed - Lost.
     *              Runs in before update – zero recursion risk.
     */
    
    public static void syncIPQAwardStatusToSubStage(Map<Id, Quote> oldMap, List<Quote> newQuotes) {
        if (oldMap == null) return;

        for (Quote q : newQuotes) {
            Quote oldQuote = oldMap.get(q.Id);
            if (oldQuote == null) continue;

            // Skip Quotes that are not undergoing any IPQ process
            if (String.isBlank(oldQuote.IPQ_Sub_Stage__c) && String.isBlank(q.IPQ_Sub_Stage__c)) {
                continue;
            }

            // Combine logic: Check if EITHER status field has changed to Won or Lost
            Boolean ipqChanged = (q.IPQ_Award_Status__c != oldQuote.IPQ_Award_Status__c && 
                                 (q.IPQ_Award_Status__c == 'Closed-Won' || q.IPQ_Award_Status__c == 'Closed-Lost'));
            
            Boolean quoteChanged = (q.Quote_Award_Status__c != oldQuote.Quote_Award_Status__c && 
                                   (q.Quote_Award_Status__c == 'Closed-Won' || q.Quote_Award_Status__c == 'Closed-Lost') &&
                                   (q.IPQ_Sub_Stage__c != 'IPQ Draft' && String.isNotBlank(q.IPQ_Sub_Stage__c)));

            if (ipqChanged || quoteChanged) {
                // Determine the target status (Prioritize Quote_Award_Status if both changed)
                String targetStatus = quoteChanged ? q.Quote_Award_Status__c : q.IPQ_Award_Status__c;

                // Update all fields to match to ensure they stay in sync
                q.IPQ_Sub_Stage__c = targetStatus;
                q.IPQ_Award_Status__c = targetStatus;
                
                // Log once per quote
                System.debug('Syncing Status Fields to: ' + targetStatus + ' for Quote: ' + q.Id);
            }
        }
    }
   /* public static void syncIPQAwardStatusToSubStage(Map<Id, Quote> oldMap, List<Quote> newQuotes) {
        if (oldMap == null) return;

        for (Quote q : newQuotes) {
            Quote oldQuote = oldMap.get(q.Id);
            if (oldQuote == null) continue;

            // Only act when the new field actually changed to one of the two values
            if (q.IPQ_Award_Status__c != oldQuote.IPQ_Award_Status__c &&
                (q.IPQ_Award_Status__c == 'Closed - Won' || 
                 q.IPQ_Award_Status__c == 'Closed - Lost')) {

                q.IPQ_Sub_Stage__c = q.IPQ_Award_Status__c;

                System.debug('IPQ Award Status synced to Sub Stage | QuoteId: ' + q.Id 
                            + ' | New Value: ' + q.IPQ_Award_Status__c);
            }
            
            if (q.Quote_Award_Status__c != oldQuote.Quote_Award_Status__c &&
                (q.Quote_Award_Status__c == 'Closed - Won' || 
                 q.Quote_Award_Status__c == 'Closed - Lost') &&
               	(q.IPQ_Sub_Stage__c != 'IPQ Draft' && q.IPQ_Sub_Stage__c != '')) {

                q.IPQ_Sub_Stage__c = q.Quote_Award_Status__c;
                 q.IPQ_Award_Status__c = q.Quote_Award_Status__c;

                System.debug('IPQ Award Status synced to Sub Stage | QuoteId: ' + q.Id 
                            + ' | New Value: ' + q.IPQ_Award_Status__c);
            }
        }
    }*/
    
   

    public static void handleIPQApprovalCompletion(Map<Id, Quote> oldMap, List<Quote> quotes) {
        if (UserInfo.getUserType() == 'Guest') {
            for (Quote q : quotes) {
                Quote oldQuote = oldMap.get(q.Id);
                if (q.IPQ_Approval_Completed__c == true && oldQuote.IPQ_Approval_Completed__c == false){
                    System.enqueueJob(new IPQTaskCreationQueueable(q.Id));
                }
            }
            return;
        }else{
            List<Task> tasksToInsert = new List<Task>();
            System.debug('IPQ Approval Completion Check');
            date myDate = date.today();

            for (Quote q : quotes) {
                Quote oldQuote = oldMap.get(q.Id);
                
                System.debug('Old IPQ Approval Completed: ' + oldQuote.IPQ_Approval_Completed__c);
                System.debug('New IPQ Approval Completed: ' + q.IPQ_Approval_Completed__c);
                // Check if IPQ_Approval_Completed__c changed to true
                if (q.IPQ_Approval_Completed__c == true && oldQuote.IPQ_Approval_Completed__c == false) {
                    // Check if Technical_Sales_Owner__c is set
                    if (q.Technical_Sales_Owner__c != null) {
                    tasksToInsert.add(new Task(
                        OwnerId = q.Technical_Sales_Owner__c,
                        WhatId = q.Id,
                        Subject = 'Scoping & Discovery',
                        Status = 'Not Started',
                        Priority = 'High',
                        Description = 'IPQ is Approved, please take further action.',
                        ActivityDate=myDate.addDays(2)
                        ));
                    }
                }
                System.debug('Tasks to Insert: ' + tasksToInsert);
            }

            if (!tasksToInsert.isEmpty()) {
                System.debug('Creating IPQ Approval Tasks: ' + tasksToInsert);
                insert tasksToInsert;
            } 
        }
    }

    public static void handleStageEmail(Map<Id, Quote> oldMap, List<Quote> newList) {

        List<Quote> quotesToSend = new List<Quote>();

        for (Quote q : newList) {
            Quote oldQ = oldMap.get(q.Id);
            if (oldQ == null) continue;

            // Stage changed
            if (q.IPQ_Sub_Stage__c != oldQ.IPQ_Sub_Stage__c) {

                if (q.IPQ_Sub_Stage__c == 'Proposal Revision' ||
                    q.IPQ_Sub_Stage__c == 'Closed-Won' ||
                    q.IPQ_Sub_Stage__c == 'Closed-Lost') {

                    quotesToSend.add(q);
                }
            }
        }

        if (quotesToSend.isEmpty()) return;

        // ---------------------------------------------------
        // 1. Get Users from Groups
        // ---------------------------------------------------
        Set<Id> allRecipients = IPQProcessHandler.getUsersFromGroups(
            new Set<String>{'Technical_Sales_User', 'Executive_Review'}
        );

        // ---------------------------------------------------
        // 2. Email Template
        // ---------------------------------------------------
        EmailTemplate et = [
            SELECT Id 
            FROM EmailTemplate 
            WHERE DeveloperName = 'IPQ_Quote_Won'
            LIMIT 1
        ];

        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();

        // ---------------------------------------------------
        // 3. Create Emails
        // ---------------------------------------------------
        for (Quote q : quotesToSend) {

            for (Id userId : allRecipients) {
                mails.add(
                    CustomizationLineItemController.createMail(userId, q.Id, et.Id)
                );
            }
        }

        // ---------------------------------------------------
        // 4. Send Emails
        // ---------------------------------------------------
        if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }
    }

    /**
     * Generates IPQ_Number__c for newly inserted Quotes.
     * Format: IPQ-00262 (5-digit zero-padded)
     * 
     * Skip generation if:
     *   - isCloneAction = true  (Multi_SI_IPQ_Clone sets this before insert)
     *   - IPQ_Number__c is already populated
     */
    // ✅ ADD THIS static variable at top — remove isCloneAction entirely
// DELETE: public static Boolean isCloneAction = false;

public static void generateIPQNumbers(List<Quote> newQuotes) {
    System.debug('=== generateIPQNumbers START ===');

    List<Quote> quotesNeedingNumber = new List<Quote>();

    for (Quote q : newQuotes) {
        System.debug('Quote: ' + q.Name + ' | IPQ_Number__c: ' + q.IPQ_Number__c);

        // ✅ ONLY generate if blank — covers ALL scenarios automatically
        // Clone paths populate this field before insert → skipped automatically
        // New quotes always have it blank → gets generated
        if (String.isBlank(q.IPQ_Number__c)) {
            quotesNeedingNumber.add(q);
        }
    }

    if (quotesNeedingNumber.isEmpty()) {
        System.debug('No quotes need IPQ number — all already populated');
        return;
    }

    // ── Find next sequence number ─────────────────────────────────────────
    Integer nextNumber = 1;
    List<Quote> existing = [
        SELECT IPQ_Number__c
        FROM Quote
        WHERE IPQ_Number__c LIKE 'IPQ-%'
        ORDER BY IPQ_Number__c DESC
        LIMIT 1
    ];

    if (!existing.isEmpty()) {
        try {
            nextNumber = Integer.valueOf(
                existing[0].IPQ_Number__c.replace('IPQ-', '')
            ) + 1;
        } catch (Exception e) {
            System.debug('Could not parse last IPQ number, starting from 1: ' + e.getMessage());
            nextNumber = 1;
        }
    }

    System.debug('Next IPQ sequence number: ' + nextNumber);

    // ── Assign numbers ────────────────────────────────────────────────────
    for (Quote q : quotesNeedingNumber) {
        q.IPQ_Number__c = 'IPQ-' + String.valueOf(nextNumber).leftPad(5, '0');
        System.debug('Assigned ' + q.IPQ_Number__c + ' to Quote: ' + q.Name);
        nextNumber++;
    }

    System.debug('=== generateIPQNumbers END ===');
}

   /* public static void syncAccountFieldsToQuote(List<Quote> newQuotes, Map<Id, Quote> oldMap) {
        // Collect quotes where QuoteAccountId is newly set (insert) or changed (update)
        Map<Id, List<Quote>> quotesByAccountId = new Map<Id, List<Quote>>();

        for (Quote q : newQuotes) {
            Boolean accountChanged = (oldMap == null)
                ? q.QuoteAccountId != null                                   // insert
                : (q.QuoteAccountId != null &&
                q.QuoteAccountId != oldMap.get(q.Id).QuoteAccountId);     // update

            if (accountChanged) {
                if (!quotesByAccountId.containsKey(q.QuoteAccountId)) {
                    quotesByAccountId.put(q.QuoteAccountId, new List<Quote>());
                }
                quotesByAccountId.get(q.QuoteAccountId).add(q);
            }
        }

        if (quotesByAccountId.isEmpty()) {
            return;
        }

        // One bulk query for all affected accounts
        Map<Id, Account> accountMap = new Map<Id, Account>([
            SELECT Id, Name, Payment_Terms__c,
                BillingStreet, BillingCity, BillingState, BillingPostalCode, BillingCountry,
                ShippingStreet, ShippingCity, ShippingState, ShippingPostalCode, ShippingCountry
            FROM Account
            WHERE Id IN :quotesByAccountId.keySet()
        ]);

        for (Id accId : quotesByAccountId.keySet()) {
            Account acc = accountMap.get(accId);
            if (acc == null) {
                continue;
            }

            for (Quote q : quotesByAccountId.get(accId)) {
                q.Payment_Terms__c = acc.Payment_Terms__c;

                // Bill To
                q.BillingName       = acc.Name;
                q.BillingStreet     = String.isBlank(acc.BillingStreet) ? null : acc.BillingStreet;
                q.BillingCity       = String.isBlank(acc.BillingCity) ? null : acc.BillingCity;
                q.BillingState      = String.isBlank(acc.BillingState) ? null : acc.BillingState;
                q.BillingPostalCode = String.isBlank(acc.BillingPostalCode) ? null : acc.BillingPostalCode;
                q.BillingCountry    = String.isBlank(acc.BillingCountry) ? null : acc.BillingCountry;

                // Ship To
                q.ShippingStreet     = String.isBlank(acc.ShippingStreet) ? null : acc.ShippingStreet;
                q.ShippingCity       = String.isBlank(acc.ShippingCity) ? null : acc.ShippingCity;
                q.ShippingState      = String.isBlank(acc.ShippingState) ? null : acc.ShippingState;
                q.ShippingPostalCode = String.isBlank(acc.ShippingPostalCode) ? null : acc.ShippingPostalCode;
                q.ShippingCountry    = String.isBlank(acc.ShippingCountry) ? null : acc.ShippingCountry;
            }
        }
    }*/
}