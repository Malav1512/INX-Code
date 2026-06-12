import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import getCustomerDetailData from '@salesforce/apex/PartnerPortalController.getCustomerDetailData';
import createContact from '@salesforce/apex/PartnerPortalController.createContact';
import createServer from '@salesforce/apex/PartnerPortalController.createServer';
import assignDevices from '@salesforce/apex/PartnerPortalController.assignDevices';
import getUnassignedDevices from '@salesforce/apex/PartnerPortalController.getUnassignedDevices';
import validateServerMachineCode from '@salesforce/apex/PartnerPortalDeviceController.validateServerMachineCode';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import { getPicklistValues, getObjectInfo } from 'lightning/uiObjectInfoApi';
import SERVER_OBJECT from '@salesforce/schema/Server__c';
import OS_FIELD from '@salesforce/schema/Server__c.OperatingSystem__c';
import ENV_FIELD from '@salesforce/schema/Server__c.ServerEnvironment__c';
const OS_LABELS = {
    '1': 'Windows Server 2022',
    '2': 'Windows Server 2019',
    '3': 'Windows Server 2016',
    '9': 'Windows 10',
    '10': 'Windows 11',
    '11': 'Windows Server 2025'
};

const ENV_LABELS = {
    '0': 'Staging',
    '1': 'Production',
    '2': 'Development',
    '3': 'Testing'
};

export default class CustomerDetail extends NavigationMixin(LightningElement) {
    @api recordId; // To be used for real backend integration

    @track activeTab = 'details';
    @track isLoading = true;
    @track isContactModalOpen = false;

    // Contact modal inputs
    @track contactName = '';
    @track contactEmail = '';
    @track contactRole = '';
    @track contactPhone = '';
    @track modalErrors = {};

    @track isServerModalOpen = false;
    @track isDeviceModalOpen = false;

    // Server modal inputs
    @track serverName = '';
    @track serverMachineCode = '';
    @track serverDescription = '';
    @track serverOS = '';
    @track serverEnv = '';
    @track isServerActive = true;
    @track serverModalErrors = {};

    // Device modal inputs
    @track selectedDeviceId = '';
    @track unassignedDevices = [];
    @track deviceModalErrors = {};

    wiredUnassignedDevicesResult;

    @track customer = {
        name: 'TechCorp Industries',
        custId: 'CUST-001',
        serverCount: 3,
        licenseCount: '10/12',
        licenseTotal: 5,
        ticketCount: 1,
        status: 'Active',
        contactCount: 2,
        deviceCount: 3,
        totalCases: 1,
        location: 'San Francisco, CA',
        address: '123 Main Street, San Francisco, CA 94102',
        lastActivity: '2 hours ago',
        addedDate: '2025-01-15'
    };

    @track contacts = [
        { id: '1', name: 'Michael Johnson', role: 'IT Manager', email: 'michael.j@techcorp.com', phone: '+1 (415) 555-0123' },
        { id: '2', name: 'Sarah Williams', role: 'Operations Director', email: 'sarah.w@techcorp.com', phone: '+1 (415) 555-0124' }
    ];

    @track servers = [
        { id: '1', name: 'Production Server 1', code: 'SERVER-001', licenseCount: 2, status: 'Active' },
        { id: '2', name: 'Production Server 2', code: 'SERVER-002', licenseCount: 2, status: 'Active' },
        { id: '3', name: 'Staging Server', code: 'SERVER-003', licenseCount: 1, status: 'Active' }
    ];

    @track licenses = [
        { id: '1', name: 'LIC-001', server: 'SERVER-001', type: 'Enterprise', activated: '2025-06-15', expires: '2026-12-31', status: 'Active' },
        { id: '2', name: 'LIC-002', server: 'SERVER-001', type: 'Enterprise', activated: '2025-07-20', expires: '2026-12-31', status: 'Active' },
        { id: '3', name: 'LIC-003', server: 'SERVER-002', type: 'Enterprise', activated: '2025-08-10', expires: '2026-12-31', status: 'Active' }
    ];

    @track devices = [
        { id: '1', name: 'TITAN', serial: 'b3d587dc89', type: 'TITAN FV5', lastModified: '2026-05-05', version: '2.1.4' },
        { id: '2', name: 'ROSTO', serial: 'a7f293bd21', type: 'ROSTO F2', lastModified: '2026-05-03', version: '1.8.2' },
        { id: '3', name: 'TFACE', serial: 'c9e482fa55', type: 'TFACE FP2', lastModified: '2026-05-01', version: '3.0.1' }
    ];

    @track cases = [
        { id: '1', ticketId: 'TKT-456', title: 'License activation issue', status: 'Open', priority: 'High', created: '2026-05-03' }
    ];

    @wire(getUnassignedDevices)
    wiredUnassignedDevices(result) {
        this.wiredUnassignedDevicesResult = result;
        if (result.data) {
            this.unassignedDevices = result.data;
        } else if (result.error) {
            console.error('Error loading unassigned devices:', result.error);
        }
    }

    get deviceOptions() {
        if (!this.unassignedDevices) return [];
        return this.unassignedDevices.map(d => ({ 
            label: d.serial ? `${d.type} (${d.serial})` : (d.type || d.name || d.id), 
            value: d.id 
        }));
    }

    @track osOptions = [];
    @track envOptions = [];

    @wire(getObjectInfo, { objectApiName: SERVER_OBJECT })
    serverObjectInfo;

    @wire(getPicklistValues, { recordTypeId: '$serverObjectInfo.data.defaultRecordTypeId', fieldApiName: OS_FIELD })
    wiredOSValues({ error, data }) {
        if (data) {
            this.osOptions = data.values.map(opt => ({
                label: OS_LABELS[opt.value] || opt.label,
                value: opt.value
            }));
            this.computeServerLabels();
        } else if (error) {
            console.error('Error fetching OS picklist:', error);
        }
    }

    @wire(getPicklistValues, { recordTypeId: '$serverObjectInfo.data.defaultRecordTypeId', fieldApiName: ENV_FIELD })
    wiredEnvValues({ error, data }) {
        if (data) {
            this.envOptions = data.values.map(opt => ({
                label: ENV_LABELS[opt.value] || opt.label,
                value: opt.value
            }));
            this.computeServerLabels();
        } else if (error) {
            console.error('Error fetching Env picklist:', error);
        }
    }

    @wire(CurrentPageReference)
    getStateParameters(pageRef) {
        if (pageRef && pageRef.state) {
            this.recordId = pageRef.state.id || '';
            if (this.recordId) {
                this.loadCustomerDetail();
            }
        }
    }

    getOSLabel(val) {
        if (!val || !this.osOptions || this.osOptions.length === 0) return '';
        const found = this.osOptions.find(opt => String(opt.value) === String(val));
        return found ? found.label : '';
    }

    getEnvLabel(val) {
        if (!val || !this.envOptions || this.envOptions.length === 0) return '';
        const found = this.envOptions.find(opt => String(opt.value) === String(val));
        return found ? found.label : '';
    }

    computeServerLabels() {
        if (this.servers && this.servers.length > 0) {
            this.servers = this.servers.map(s => ({
                ...s,
                osLabel: this.getOSLabel(s.operatingSystem),
                envLabel: this.getEnvLabel(s.serverEnvironment)
            }));
        }
    }

    loadCustomerDetail() {
        this.isLoading = true;
        getCustomerDetailData({ accountId: this.recordId })
            .then(data => {
                if (data) {
                    this.customer = data.customer;
                    this.contacts = data.contacts;
                    this.servers = data.servers || [];
                    this.computeServerLabels();
                    this.licenses = data.licenses;
                    this.devices = data.devices;
                    this.cases = data.cases;
                }
            })
            .catch(error => {
                console.error('Error fetching customer detail data:', error);
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    handleBack() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Customer_Management__c'
            }
        });
    }

    handleTabClick(event) {
        this.activeTab = event.target.dataset.tab;
    }

    get isDetailsActive() { return this.activeTab === 'details'; }
    get isContactsActive() { return this.activeTab === 'contacts'; }
    get isServersActive() { return this.activeTab === 'servers'; }
    get isLicensesActive() { return this.activeTab === 'licenses'; }
    get isDevicesActive() { return this.activeTab === 'devices'; }
    get isCasesActive() { return this.activeTab === 'cases'; }

    get detailsTabClass() { return this.activeTab === 'details' ? 'tab-pill active' : 'tab-pill'; }
    get contactsTabClass() { return this.activeTab === 'contacts' ? 'tab-pill active' : 'tab-pill'; }
    get serversTabClass() { return this.activeTab === 'servers' ? 'tab-pill active' : 'tab-pill'; }
    get licensesTabClass() { return this.activeTab === 'licenses' ? 'tab-pill active' : 'tab-pill'; }
    get devicesTabClass() { return this.activeTab === 'devices' ? 'tab-pill active' : 'tab-pill'; }
    get casesTabClass() { return this.activeTab === 'cases' ? 'tab-pill active' : 'tab-pill'; }

    get hasContacts() { return this.contacts && this.contacts.length > 0; }
    get hasServers() { return this.servers && this.servers.length > 0; }
    get hasLicenses() { return this.licenses && this.licenses.length > 0; }
    get hasDevices() { return this.devices && this.devices.length > 0; }
    get hasCases() { return this.cases && this.cases.length > 0; }

    handleCreateCase() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Create_Case__c'
            }
        });
    }

    handleEdit() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Add_Customer__c'
            },
            state: {
                recordId: this.recordId
            }
        });
    }

    handleOpenContactModal() {
        this.contactName = '';
        this.contactEmail = '';
        this.contactRole = '';
        this.contactPhone = '';
        this.modalErrors = {};
        this.isContactModalOpen = true;
    }

    handleCloseContactModal() {
        this.isContactModalOpen = false;
        this.modalErrors = {};
    }

    handleContactNameChange(event) { this.contactName = event.target.value; }
    handleContactEmailChange(event) { this.contactEmail = event.target.value; }
    handleContactRoleChange(event) { this.contactRole = event.target.value; }
    handleContactPhoneChange(event) { this.contactPhone = event.target.value; }

    handleCreateContactSubmit() {
        this.modalErrors = {};

        if (!this.contactName) {
            this.modalErrors.name = 'Name is required';
        }
        if (!this.contactEmail) {
            this.modalErrors.email = 'Email is required';
        } else if (!this.contactEmail.includes('@') || !this.contactEmail.includes('.')) {
            this.modalErrors.email = 'Enter a valid email address';
        }
        if (!this.contactRole) {
            this.modalErrors.role = 'Designation is required';
        }
        if (!this.contactPhone) {
            this.modalErrors.phone = 'Mobile is required';
        }

        if (Object.keys(this.modalErrors).length > 0) {
            return;
        }

        this.isLoading = true;
        createContact({
            accountId: this.recordId,
            name: this.contactName,
            email: this.contactEmail,
            role: this.contactRole,
            phone: this.contactPhone
        })
        .then(() => {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Contact created successfully',
                    variant: 'success'
                })
            );
            this.isContactModalOpen = false;
            this.loadCustomerDetail();
        })
        .catch(error => {
            console.error('Error creating contact:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error creating contact',
                    message: error.body ? error.body.message : error.message,
                    variant: 'error'
                })
            );
        })
        .finally(() => {
            this.isLoading = false;
        });
    }

    handleOpenServerModal() {
        this.serverName = '';
        this.serverMachineCode = '';
        this.serverDescription = '';
        this.serverOS = '';
        this.serverEnv = '';
        this.serverModalErrors = {};
        this.isServerModalOpen = true;
    }

    handleCloseServerModal() {
        this.isServerModalOpen = false;
        this.serverModalErrors = {};
    }

    handleServerNameChange(event) { this.serverName = event.target.value; }
    handleServerMachineCodeChange(event) { this.serverMachineCode = event.target.value; }
    handleServerDescriptionChange(event) { this.serverDescription = event.target.value; }
    handleServerOSChange(event) { this.serverOS = event.target.value; }
    handleServerEnvChange(event) { this.serverEnv = event.target.value; }
    handleServerStatusChange(event) { this.isServerActive = event.target.checked; }

    async handleCreateServerSubmit() {
        this.serverModalErrors = {};

        if (!this.serverName) {
            this.serverModalErrors.name = 'Server Name is required';
        }
        if (!this.serverMachineCode) {
            this.serverModalErrors.machineCode = 'Machine Code is required';
        }

        if (Object.keys(this.serverModalErrors).length > 0) {
            this.serverModalErrors = { ...this.serverModalErrors };
            return;
        }

        this.isLoading = true;
        try {
            const isValid = await validateServerMachineCode({ machineCode: this.serverMachineCode });
            if (isValid) {
                await createServer({
                    accountId: this.recordId,
                    name: this.serverName,
                    machineCode: this.serverMachineCode,
                    description: this.serverDescription,
                    isActive: this.isServerActive,
                    operatingSystem: this.serverOS,
                    serverEnvironment: this.serverEnv
                });
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Server added successfully',
                        variant: 'success'
                    })
                );
                this.isServerModalOpen = false;
                this.loadCustomerDetail();
            } else {
                this.serverModalErrors = {
                    machineCode: 'Invalid Machine Code in LMS.'
                };
                this.isLoading = false;
            }
        } catch (error) {
            console.error('Error creating/validating server:', error);
            const errMsg = error.body ? error.body.message : error.message;
            this.serverModalErrors = {
                machineCode: errMsg || 'Error validating machine code in LMS.'
            };
            this.isLoading = false;
        }
    }

    handleOpenDeviceModal() {
        this.selectedDeviceId = '';
        this.deviceModalErrors = {};
        this.isDeviceModalOpen = true;
        if (this.wiredUnassignedDevicesResult) {
            refreshApex(this.wiredUnassignedDevicesResult);
        }
    }

    handleCloseDeviceModal() {
        this.isDeviceModalOpen = false;
        this.deviceModalErrors = {};
    }

    handleDeviceChange(event) {
        this.selectedDeviceId = event.detail.value;
    }

    handleAssignDeviceSubmit() {
        this.deviceModalErrors = {};

        if (!this.selectedDeviceId) {
            this.deviceModalErrors.deviceId = 'Please select a device';
        }

        if (Object.keys(this.deviceModalErrors).length > 0) {
            return;
        }

        this.isLoading = true;
        assignDevices({
            accountId: this.recordId,
            deviceIds: [this.selectedDeviceId]
        })
        .then(() => {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Device assigned successfully',
                    variant: 'success'
                })
            );
            this.isDeviceModalOpen = false;
            if (this.wiredUnassignedDevicesResult) {
                refreshApex(this.wiredUnassignedDevicesResult);
            }
            this.loadCustomerDetail();
        })
        .catch(error => {
            console.error('Error assigning device:', error);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error assigning device',
                    message: error.body ? error.body.message : error.message,
                    variant: 'error'
                })
            );
        })
        .finally(() => {
            this.isLoading = false;
        });
    }
}
