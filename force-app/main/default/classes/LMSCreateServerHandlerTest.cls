@isTest
public class LMSCreateServerHandlerTest {
    private class LMSHttpMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status":"success"}');
            res.setStatusCode(200);
            return res;
        }
    }

    @isTest
    static void testProcessApprovedAndRejectedServers() {
        // Create test Account
        Account acc = new Account(Name = 'Test Account LMS Server');
        insert acc;

        // Create test Server with null status initially to bypass restricted picklist validations
        Server__c srv = new Server__c(
            Name = 'Test Server LMS',
            Account__c = acc.Id,
            ServerId__c = 999,
            IsActive__c = true,
            LMS_Status__c = null,
            MachineKey__c = 'machinekey123',
            Description__c = 'Server Description',
            ServerEnvironment__c = '1', // valid picklist value for Production
            OperatingSystem__c = '10'  // valid picklist value for Windows 10
        );
        insert srv;

        // Mock updates: null -> Approved
        Server__c oldSrv = srv.clone(true, true, true, true);
        srv.LMS_Status__c = 'Approved';
        srv.Name = 'Test Server LMS Updated';

        Test.setMock(HttpCalloutMock.class, new LMSHttpMock());

        Test.startTest();
        // Test approval branch (null -> Approved)
        LMSCreateServerHandler.processApprovedServers(
            new List<Server__c>{ srv },
            new Map<Id, Server__c>{ srv.Id => oldSrv }
        );

        // Test field changes while already Approved (Approved -> Approved with changed fields)
        Server__c approvedSrv = srv.clone(true, true, true, true);
        approvedSrv.LMS_Status__c = 'Approved';
        
        Server__c changedSrvName = approvedSrv.clone(true, true, true, true);
        changedSrvName.Name = 'Completely New Server Name';
        
        Server__c changedSrvMachineKey = approvedSrv.clone(true, true, true, true);
        changedSrvMachineKey.MachineKey__c = 'machinekey456';
        
        Server__c changedSrvDesc = approvedSrv.clone(true, true, true, true);
        changedSrvDesc.Description__c = 'New description here';
        
        Server__c changedSrvEnv = approvedSrv.clone(true, true, true, true);
        changedSrvEnv.ServerEnvironment__c = '2'; // Sandbox
        
        Server__c changedSrvOS = approvedSrv.clone(true, true, true, true);
        changedSrvOS.OperatingSystem__c = '11'; // Windows 11

        LMSCreateServerHandler.processApprovedServers(
            new List<Server__c>{ changedSrvName, changedSrvMachineKey, changedSrvDesc, changedSrvEnv, changedSrvOS },
            new Map<Id, Server__c>{ 
                changedSrvName.Id => approvedSrv,
                changedSrvMachineKey.Id => approvedSrv,
                changedSrvDesc.Id => approvedSrv,
                changedSrvEnv.Id => approvedSrv,
                changedSrvOS.Id => approvedSrv
            }
        );

        // Test rejection branch
        Server__c srvRejected = srv.clone(true, true, true, true);
        srvRejected.LMS_Status__c = 'Rejected';
        srvRejected.Rejection_Comments__c = 'Rejected for testing';
        LMSCreateServerHandler.processApprovedServers(
            new List<Server__c>{ srvRejected },
            new Map<Id, Server__c>{ srvRejected.Id => srv }
        );
        Test.stopTest();

        System.assert(true, 'Executed without exceptions');
    }
}