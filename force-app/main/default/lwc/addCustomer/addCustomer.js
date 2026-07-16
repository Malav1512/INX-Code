import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getUnassignedDevices from '@salesforce/apex/PartnerPortalDeviceController.getUnassignedDevices';
import saveCustomerWithServersAndDevices from '@salesforce/apex/PartnerPortalDeviceController.saveCustomerWithServersAndDevices';
import getCustomerForEdit from '@salesforce/apex/PartnerPortalDeviceController.getCustomerForEdit';
import updateCustomerWithServersAndDevices from '@salesforce/apex/PartnerPortalDeviceController.updateCustomerWithServersAndDevices';
import validateServerMachineCode from '@salesforce/apex/PartnerPortalDeviceController.validateServerMachineCode';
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

export default class AddCustomer extends NavigationMixin(LightningElement) {
    @track isModalOpen = false;
    @track modalTitle = '';
    @track modalBtnLabel = '';
    
    @track isContactModal = false;
    @track isServerModal = false;
    @track isDeviceModal = false;

    // Edit mode
    @track recordId = '';
    @track isLoading = false;
    @track errorMessage = '';
    @track successMessage = '';
    @track modalErrors = {};

    // Removed IDs tracking for edit mode
    @track removedContactIds = [];
    @track removedServerIds = [];
    @track removedDeviceIds = [];

    // Customer Form Inputs
    @track customerName = '';
    @track customerLocation = '';
    @track customerAddress = '';

    // Contact Modal Form Inputs
    @track modalContactName = '';
    @track modalContactEmail = '';
    @track modalContactRole = '';
    @track modalContactPhone = '';

    // Server Modal Form Inputs
    @track modalServerName = '';
    @track modalServerMachineCode = '';
    @track modalServerDescription = '';
    @track modalServerOS = '';
    @track modalServerEnv = '';
    // @track modalServerStatus = 'Active';

    // Device Assignment Inputs
    @track modalSelectedDeviceId = '';
    @track unassignedDevices = [];

    // Added Lists to Display
    @track contacts = [];
    @track servers = [];
    @track devices = [];

    @track sourcePage = '';

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        if (pageRef && pageRef.state) {
            this.recordId = pageRef.state.recordId || '';
            this.sourcePage = pageRef.state.c__source || '';
            if (this.recordId) {
                this.loadCustomerData();
            }
        }
    }

    wiredUnassignedDevicesResult;

    @wire(getUnassignedDevices)
    wiredDevices(result) {
        this.wiredUnassignedDevicesResult = result;
        if (result.data) {
            this.unassignedDevices = result.data;
        } else if (result.error) {
            console.error('Error loading devices:', result.error);
        }
    }

    // ─── Computed Getters ────────────────────────────────────────────

    get isEditMode() {
        return !!this.recordId;
    }

    get errorTitle() {
        return this.isEditMode ? 'Error updating customer' : 'Error saving customer';
    }

    get pageTitle() {
        return this.isEditMode ? 'Edit Customer' : 'New Customer';
    }

    get pageSubtitle() {
        return this.isEditMode
            ? this.recordId
            : 'Fill in customer details to add them to your portal';
    }

    get submitButtonLabel() {
        return this.isEditMode ? 'Save Changes' : 'Add Customer';
    }

    get hasContacts() { return this.contacts.length > 0; }
    get hasServers() { return this.servers.length > 0; }
    get hasDevices() { return this.devices.length > 0; }

    get deviceOptions() {
        if (!this.unassignedDevices) return [];
        // In edit mode, exclude already-assigned devices
        const assignedIds = new Set(this.devices.map(d => d.id));
        return this.unassignedDevices
            .filter(d => !assignedIds.has(d.id))
            .map(d => ({ 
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
        } else if (error) {
            console.error('Error fetching Env picklist:', error);
        }
    }

    // ─── Load Customer Data for Edit ────────────────────────────────

    loadCustomerData() {
        this.isLoading = true;
        getCustomerForEdit({ accountId: this.recordId })
            .then(result => {
                this.customerName = result.customerName || '';
                this.customerLocation = result.location || '';
                this.customerAddress = result.address || '';

                // Map contacts
                this.contacts = (result.contacts || []).map(c => ({
                    id: c.id,
                    name: c.name || '',
                    email: c.email || '',
                    role: c.role || '',
                    phone: c.phone || ''
                }));

                // Map servers
                this.servers = (result.servers || []).map(s => ({
                    id: s.id,
                    name: s.name || '',
                    machineCode: s.machineCode || '',
                    description: s.description || '',
                    operatingSystem: s.operatingSystem || '',
                    serverEnvironment: s.serverEnvironment || '',
                    status: s.status || 'Active'
                }));

                // Map devices
                this.devices = (result.devices || []).map(d => ({
                    id: d.id,
                    name: d.serial ? `${d.type} (${d.serial})` : (d.type || d.name || d.id)
                }));

                this.isLoading = false;
            })
            .catch(error => {
                console.error('Error loading customer:', error);
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: 'Could not load customer data',
                        variant: 'error'
                    })
                );
                this.isLoading = false;
            });
    }

    // ─── Customer Form Change Handlers ──────────────────────────────

    handleCustomerNameChange(event) { this.customerName = event.target.value; }
    handleLocationChange(event) { this.customerLocation = event.target.value; }
    handleAddressChange(event) { this.customerAddress = event.target.value; }

    // ─── Contact Modal Change Handlers ──────────────────────────────

    handleContactNameChange(event) { this.modalContactName = event.target.value; }
    handleContactEmailChange(event) { this.modalContactEmail = event.target.value; }
    handleContactRoleChange(event) { this.modalContactRole = event.target.value; }
    handleContactPhoneChange(event) { this.modalContactPhone = event.target.value; }

    // ─── Server Modal Change Handlers ───────────────────────────────

    handleServerNameChange(event) { this.modalServerName = event.target.value; }
    handleServerMachineCodeChange(event) { this.modalServerMachineCode = event.target.value; }
    handleServerDescriptionChange(event) { this.modalServerDescription = event.target.value; }
    handleServerOSChange(event) { this.modalServerOS = event.detail.value; }
    handleServerEnvChange(event) { this.modalServerEnv = event.detail.value; }
    handleServerStatusChange(event) { this.modalServerStatus = event.target.value; }

    // ─── Device Modal Change Handlers ───────────────────────────────

    handleDeviceChange(event) { this.modalSelectedDeviceId = event.detail.value; }

    // ─── Remove Handlers ────────────────────────────────────────────

    handleRemoveContact(event) {
        const contactId = event.currentTarget.dataset.id;
        // Track for deletion if it's a real Salesforce record
        if (contactId && !contactId.startsWith('contact_')) {
            this.removedContactIds = [...this.removedContactIds, contactId];
        }
        this.contacts = this.contacts.filter(c => c.id !== contactId);
    }

    handleRemoveServer(event) {
        const serverId = event.currentTarget.dataset.id;
        if (serverId && !serverId.startsWith('server_')) {
            this.removedServerIds = [...this.removedServerIds, serverId];
        }
        this.servers = this.servers.filter(s => s.id !== serverId);
    }

    handleRemoveDevice(event) {
        const deviceId = event.currentTarget.dataset.id;
        if (deviceId && !deviceId.startsWith('MOCK_')) {
            this.removedDeviceIds = [...this.removedDeviceIds, deviceId];
        }
        this.devices = this.devices.filter(d => d.id !== deviceId);
    }

    // ─── Navigation ─────────────────────────────────────────────────

    handleCancel() {
        if (this.sourcePage) {
            let statePayload = {};
            if (this.sourcePage === 'Customer_Detail__c') {
                statePayload = { id: this.recordId };
            }
            this[NavigationMixin.Navigate]({
                type: 'comm__namedPage',
                attributes: {
                    name: this.sourcePage
                },
                state: statePayload
            });
        } else {
            if (this.isEditMode) {
                this[NavigationMixin.Navigate]({
                    type: 'comm__namedPage',
                    attributes: {
                        name: 'Customer_Detail__c'
                    },
                    state: {
                        id: this.recordId
                    }
                });
            } else {
                this[NavigationMixin.Navigate]({
                    type: 'comm__namedPage',
                    attributes: {
                        name: 'Home'
                    }
                });
            }
        }
    }

    handleBack() {
        if (this.sourcePage) {
            let statePayload = {};
            if (this.sourcePage === 'Customer_Detail__c') {
                statePayload = { id: this.recordId };
            }
            this[NavigationMixin.Navigate]({
                type: 'comm__namedPage',
                attributes: {
                    name: this.sourcePage
                },
                state: statePayload
            });
        } else {
            if (this.isEditMode) {
                this[NavigationMixin.Navigate]({
                    type: 'comm__namedPage',
                    attributes: {
                        name: 'Customer_Detail__c'
                    },
                    state: {
                        id: this.recordId
                    }
                });
            } else {
                this[NavigationMixin.Navigate]({
                    type: 'comm__namedPage',
                    attributes: {
                        name: 'Home'
                    }
                });
            }
        }
    }

    // ─── Modal Handlers ─────────────────────────────────────────────

    openContactModal() {
        this.resetModals();
        this.modalTitle = 'Add Contact Person';
        this.modalBtnLabel = 'Add Contact';
        this.isContactModal = true;
        this.isModalOpen = true;
    }

    openServerModal() {
        this.resetModals();
        this.modalTitle = 'Add Server';
        this.modalBtnLabel = 'Add Server';
        this.isServerModal = true;
        this.isModalOpen = true;
    }

    openDeviceModal() {
        this.resetModals();
        this.modalTitle = 'Assign Device';
        this.modalBtnLabel = 'Assign Device';
        this.isDeviceModal = true;
        this.isModalOpen = true;
    }

    async handleModalSubmit() {
        this.modalErrors = {};

        if (this.isContactModal) {
            if (!this.modalContactName) {
                this.modalErrors.name = 'Name is required';
            }
            if (!this.modalContactEmail) {
                this.modalErrors.email = 'Email is required';
            } else if (!this.modalContactEmail.includes('@') || !this.modalContactEmail.includes('.')) {
                this.modalErrors.email = 'Enter a valid email address';
            }
            if (!this.modalContactRole) {
                this.modalErrors.role = 'Designation is required';
            }
            if (!this.modalContactPhone) {
                this.modalErrors.phone = 'Mobile is required';
            }

            if (Object.keys(this.modalErrors).length > 0) {
                return;
            }

            this.contacts = [...this.contacts, { 
                id: 'contact_' + Date.now(), 
                name: this.modalContactName, 
                email: this.modalContactEmail,
                role: this.modalContactRole,
                phone: this.modalContactPhone
            }];
            this.closeModals();
        } else if (this.isServerModal) {
            if (!this.modalServerName) {
                this.modalErrors.name = 'Server Name is required';
            }
            if (!this.modalServerMachineCode) {
                this.modalErrors.machineCode = 'Machine Code is required';
            }

            if (Object.keys(this.modalErrors).length > 0) {
                return;
            }

            this.isLoading = true;
            try {
                const isValid = await validateServerMachineCode({ machineCode: this.modalServerMachineCode });
                if (isValid) {
                    this.servers = [...this.servers, { 
                        id: 'server_' + Date.now(), 
                        name: this.modalServerName, 
                        machineCode: this.modalServerMachineCode, 
                        description: this.modalServerDescription,
                        operatingSystem: this.modalServerOS,
                        serverEnvironment: this.modalServerEnv,
                        status: this.modalServerStatus 
                    }];
                    this.closeModals();
                } else {
                    this.modalErrors = {
                        machineCode: 'Invalid Machine Code in LMS.'
                    };
                }
            } catch (error) {
                console.error('Validation error: ', error);
                const errMsg = error.body ? error.body.message : error.message;
                this.modalErrors = {
                    machineCode: errMsg || 'Error validating with LMS.'
                };
            } finally {
                this.isLoading = false;
            }
        } else if (this.isDeviceModal) {
            if (!this.modalSelectedDeviceId) {
                this.modalErrors.deviceId = 'Please select a device';
                return;
            }
            const found = this.unassignedDevices.find(d => d.id === this.modalSelectedDeviceId);
            if (found) {
                const mappedDevice = {
                    id: found.id,
                    name: found.serial ? `${found.type} (${found.serial})` : (found.type || found.name || found.id)
                };
                this.devices = [...this.devices, mappedDevice];
            }
            this.closeModals();
        }
    }

    closeModals() {
        this.isModalOpen = false;
        this.resetModals();
    }

    resetModals() {
        this.isContactModal = false;
        this.isServerModal = false;
        this.isDeviceModal = false;
        this.modalErrors = {};
        
        this.modalContactName = '';
        this.modalContactEmail = '';
        this.modalContactRole = '';
        this.modalContactPhone = '';
        
        this.modalServerName = '';
        this.modalServerMachineCode = '';
        this.modalServerDescription = '';
        this.modalServerOS = '';
        this.modalServerEnv = '';
        // this.modalServerStatus = 'Active';
        
        this.modalSelectedDeviceId = '';
    }

    handleCloseErrorBanner() {
        this.errorMessage = '';
    }

    handleCloseSuccessBanner() {
        this.successMessage = '';
    }

    scrollErrorIntoView() {
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            const container = this.template.querySelector('.add-customer-wrapper');
            if (container) {
                container.scrollIntoView({ behavior: 'smooth', block: 'start' });
            }
        }, 100);
    }

    // ─── Submit (Create or Update) ──────────────────────────────────

    handleSubmit() {
        this.errorMessage = '';
        if (!this.customerName) {
            this.errorMessage = 'Customer Name is required';
            this.scrollErrorIntoView();
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Customer Name is required',
                    variant: 'error'
                })
            );
            return;
        }

        this.isLoading = true;

        if (this.isEditMode) {
            this._updateCustomer();
        } else {
            this._createCustomer();
        }
    }

    _createCustomer() {
        const serversList = this.servers.map(s => ({
            name: s.name,
            machineCode: s.machineCode,
            description: s.description,
            operatingSystem: s.operatingSystem,
            serverEnvironment: s.serverEnvironment,
            status: s.status
        }));

        const contactsList = this.contacts.map(c => ({
            name: c.name,
            email: c.email,
            role: c.role,
            phone: c.phone
        }));

        const deviceIds = this.devices.map(d => d.id);

        saveCustomerWithServersAndDevices({
            customerName: this.customerName,
            location: this.customerLocation,
            address: this.customerAddress,
            servers: serversList,
            deviceIds: deviceIds,
            contacts: contactsList
        })
        .then((accountId) => {
            this.successMessage = 'Customer added successfully! Redirecting...';
            this.errorMessage = '';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Customer added successfully',
                    variant: 'success'
                })
            );
            try {
                document.dispatchEvent(new CustomEvent('refreshnotifications'));
            } catch (e) {
                console.warn('Could not dispatch refreshnotifications event:', e);
            }
            this.isLoading = false;
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                if (this.sourcePage) {
                    this[NavigationMixin.Navigate]({
                        type: 'comm__namedPage',
                        attributes: { name: this.sourcePage }
                    });
                } else {
                    this[NavigationMixin.Navigate]({
                        type: 'comm__namedPage',
                        attributes: { name: 'Home' }
                    });
                }
            }, 2000);
        })
        .catch(error => {
            console.error('Error saving customer:', error);
            this.errorMessage = error.body ? error.body.message : error.message;
            this.successMessage = '';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error saving customer',
                    message: this.errorMessage,
                    variant: 'error'
                })
            );
            this.isLoading = false;
            this.scrollErrorIntoView();
        });
    }

    _updateCustomer() {
        const serversList = this.servers.map(s => ({
            id: s.id,
            name: s.name,
            machineCode: s.machineCode,
            description: s.description,
            operatingSystem: s.operatingSystem,
            serverEnvironment: s.serverEnvironment,
            status: s.status
        }));

        const contactsList = this.contacts.map(c => ({
            id: c.id,
            name: c.name,
            email: c.email,
            role: c.role,
            phone: c.phone
        }));

        // Only new device IDs (ones added during this edit session)
        const newDeviceIds = this.devices
            .filter(d => !d.id.startsWith('MOCK_'))
            .map(d => d.id);

        updateCustomerWithServersAndDevices({
            accountId: this.recordId,
            customerName: this.customerName,
            location: this.customerLocation,
            address: this.customerAddress,
            contacts: contactsList,
            servers: serversList,
            deviceIds: newDeviceIds,
            removedContactIds: this.removedContactIds,
            removedServerIds: this.removedServerIds,
            removedDeviceIds: this.removedDeviceIds
        })
        .then(() => {
            this.successMessage = 'Customer updated successfully! Redirecting...';
            this.errorMessage = '';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Customer updated successfully',
                    variant: 'success'
                })
            );
            try {
                document.dispatchEvent(new CustomEvent('refreshnotifications'));
            } catch (e) {
                console.warn('Could not dispatch refreshnotifications event:', e);
            }
            this.isLoading = false;
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                if (this.sourcePage) {
                    let statePayload = {};
                    if (this.sourcePage === 'Customer_Detail__c') {
                        statePayload = { id: this.recordId };
                    }
                    this[NavigationMixin.Navigate]({
                        type: 'comm__namedPage',
                        attributes: { name: this.sourcePage },
                        state: statePayload
                    });
                } else {
                    this[NavigationMixin.Navigate]({
                        type: 'comm__namedPage',
                        attributes: { name: 'Customer_Detail__c' },
                        state: { id: this.recordId }
                    });
                }
            }, 2000);
        })
        .catch(error => {
            console.error('Error updating customer:', error);
            this.errorMessage = error.body ? error.body.message : error.message;
            this.successMessage = '';
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error updating customer',
                    message: this.errorMessage,
                    variant: 'error'
                })
            );
            this.isLoading = false;
            this.scrollErrorIntoView();
        });
    }
}